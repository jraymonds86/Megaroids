// UI/AppShell.swift
// Top-level state machine wiring the attract cycle, game, high-score entry,
// and high-score table together.
//
// AppShell (class) owns all subsystems and drives the 60 Hz tick for
// non-game phases.  GameEngine has its own timer while the game is running.
// AppShellView (struct) renders the current phase and applies integer scaling.

import SwiftUI
import AppKit

// MARK: - Phase

enum AppShellPhase {
    case attract
    case wipingToGame(wipeY: CGFloat)
    case game
    case highScoreEntry(score: Int, wave: Int, rank: Int)
    case wipingToTable(wipeY: CGFloat)
    case highScoreTable(tick: Int)
    case wipingGameToAttract(wipeY: CGFloat)
    case wipingTableToAttract(wipeY: CGFloat)
}

// MARK: - AppShell

@Observable
@MainActor
final class AppShell {

    // MARK: Subsystems (observable; read by AppShellView)

    let engine     = GameEngine()
    let store      = HighScoreStore()
    let attract    = AttractCycle()
    let entryState = HighScoreEntryState()

    private(set) var phase: AppShellPhase = .attract

    // Tick counter for the entry screen's blink animation (independent of idleTick).
    private(set) var entryDisplayTick: Int = 0

    // Callbacks wired by AppShellView so AppShell can toggle debug views.
    var onToggleSpriteDebug: (() -> Void)?
    var onToggleSoundDebug:  (() -> Void)?

    // MARK: Private

    private var shellTimer: Timer?
    private var keyMonitor: Any?

    // MARK: - Lifecycle

    func start() {
        guard shellTimer == nil else { return }
        installKeyMonitor()
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated { self.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        shellTimer = t
    }

    func stop() {
        shellTimer?.invalidate()
        shellTimer = nil
        removeKeyMonitor()
        engine.stop()
    }

    // MARK: - 60 Hz tick

    private func tick() {
        switch phase {

        case .attract:
            attract.tick()
            if attract.wantsGameStart {
                attract.resetGameStart()
                beginWipeToGame()
            }

        case .wipingToGame(var y):
            y += CGFloat(WIPE_SPEED)
            if y >= CGFloat(LOGICAL_HEIGHT) {
                phase = .game
            } else {
                phase = .wipingToGame(wipeY: y)
            }

        case .game:
            // GameEngine drives its own timer; we just poll for game-over.
            if engine.state == .title {
                handleGameOver()
            }

        case .highScoreEntry(let score, let wave, _):
            entryDisplayTick += 1
            entryState.tick()
            if let initials = entryState.submittedInitials {
                handleEntrySubmitted(initials: initials, score: score, wave: wave)
            }

        case .wipingToTable(var y):
            y += CGFloat(WIPE_SPEED)
            if y >= CGFloat(LOGICAL_HEIGHT) {
                phase = .highScoreTable(tick: 0)
            } else {
                phase = .wipingToTable(wipeY: y)
            }

        case .highScoreTable(let t):
            let next = t + 1
            if next >= SCORES_DURATION {
                beginWipeTableToAttract()
            } else {
                phase = .highScoreTable(tick: next)
            }

        case .wipingGameToAttract(var y):
            y += CGFloat(WIPE_SPEED)
            if y >= CGFloat(LOGICAL_HEIGHT) {
                phase = .attract
            } else {
                phase = .wipingGameToAttract(wipeY: y)
            }

        case .wipingTableToAttract(var y):
            y += CGFloat(WIPE_SPEED)
            if y >= CGFloat(LOGICAL_HEIGHT) {
                store.clearRecentHighlight()
                phase = .attract
            } else {
                phase = .wipingTableToAttract(wipeY: y)
            }
        }
    }

    // MARK: - Transitions

    private func beginWipeToGame() {
        engine.beginGame()
        engine.start()
        phase = .wipingToGame(wipeY: 0)
    }

    private func handleGameOver() {
        engine.stop()
        let score = engine.lastScore
        let wave  = engine.lastWave
        if store.qualifiesForHighScore(wave: wave, score: score) {
            let rank = store.provisionalRank(wave: wave, score: score)
            entryState.reset()
            entryDisplayTick = 0
            phase = .highScoreEntry(score: score, wave: wave, rank: rank)
        } else {
            attract.reset(to: .title)
            phase = .wipingGameToAttract(wipeY: 0)
        }
    }

    private func handleEntrySubmitted(initials: String, score: Int, wave: Int) {
        store.insertScore(HighScoreEntry(initials: initials, score: score, wave: wave))
        phase = .wipingToTable(wipeY: 0)
    }

    private func beginWipeTableToAttract() {
        attract.reset(to: .howToPlay)
        phase = .wipingTableToAttract(wipeY: 0)
    }

    /// Reset the leaderboard to defaults and return to attract.
    func clearHighScores() {
        store.resetToDefaults()
        switch phase {
        case .highScoreEntry, .wipingToTable, .highScoreTable, .wipingTableToAttract:
            attract.reset(to: .title)
            phase = .attract
        default:
            break
        }
    }

    // MARK: - Key routing

    /// Returns false to consume the event, true to pass it through.
    /// All parameters are Sendable value types extracted before crossing into MainActor.
    private func handleKey(keyCode: UInt16,
                           modifiers: NSEvent.ModifierFlags,
                           characters: String?) -> Bool {
        if modifiers.contains(.command) {
            switch keyCode {
            case 2: onToggleSpriteDebug?(); return false  // Cmd+D
            case 1: onToggleSoundDebug?();  return false  // Cmd+S
            case 3:                                       // Cmd+F family
                if modifiers.contains(.control) {
                    NSApp.mainWindow?.toggleFullScreen(nil)
                    return false
                }
                return true
            default: return true                          // Cmd+other: let through
            }
        }

        // Globe/fn-modified keys are system shortcuts (e.g. Globe+F = Enter Full Screen).
        if modifiers.contains(.function) { return true }

        switch phase {

        case .attract:
            attract.handleAnyKey()
            return false

        case .highScoreEntry:
            routeEntryKey(keyCode: keyCode, characters: characters)
            return false

        case .highScoreTable:
            beginWipeTableToAttract()
            return false

        case .game, .wipingToGame:
            // GameEngine owns all key events during active play — its own
            // keyDownMonitor inserts into pressedKeys and consumes game keys.
            // Returning true here lets GameEngine's monitor be the sole arbiter,
            // eliminating any race between the two monitor chains that would
            // leave pressedKeys empty and movement controls unresponsive.
            return true

        case .wipingToTable, .wipingGameToAttract, .wipingTableToAttract:
            // Engine is stopped during these transitions; consume events to
            // prevent the OS alert beep on game keys pressed during the wipe.
            return false
        }
    }

    private func routeEntryKey(keyCode: UInt16, characters: String?) {
        switch keyCode {
        case 36: entryState.processKey(.returnKey)
        case 51: entryState.processKey(.delete)
        case 53: entryState.processKey(.escape)
        default:
            if let ch = characters?.first {
                entryState.processKey(.character(ch))
            }
        }
    }

    // MARK: - NSEvent monitor

    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            // Extract Sendable values before entering MainActor.assumeIsolated so that
            // NSEvent itself (non-Sendable) never crosses the isolation boundary.
            let keyCode   = event.keyCode
            let modifiers = event.modifierFlags
            let chars     = event.characters
            let passThrough = MainActor.assumeIsolated {
                self.handleKey(keyCode: keyCode, modifiers: modifiers, characters: chars)
            }
            return passThrough ? event : nil
        }
    }

    private func removeKeyMonitor() {
        if let m = keyMonitor { NSEvent.removeMonitor(m); keyMonitor = nil }
    }
}

// MARK: - AppShellView

struct AppShellView: View {

    @Environment(AppState.self) private var appState
    @State private var shell = AppShell()
    @State private var showClearAlert = false

    private static let surroundColor = Color(white: 0.18)
    private static let borderColor   = Color(white: 0.38)

    // Red ship icon — colored CGImage; precomputed once at app launch.
    private static let redShipIcon: CGImage? = CRTRenderer.coloredImageGlyph8(
        data: small_ship, startIndex: 0, rowCount: 10,
        r: 0xFF, g: 0x33, b: 0x33
    )
    private static let hudIconLogicalX = 8 + SCORE_DIGITS * 8 + 8   // = 64
    private static let hudIconLogicalY = 4

    var body: some View {
        GeometryReader { geo in
            let scale = CGFloat(shell.engine.renderer.scaleFactor)
            let W     = CGFloat(LOGICAL_WIDTH)  * scale
            let H     = CGFloat(LOGICAL_HEIGHT) * scale

            // All content renders at logical size (512×342); one scaleEffect
            // at this level scales everything uniformly.  At integer scale
            // factors, scaleEffect is pixel-perfect (bilinear == nearest-neighbor).
            mainContent
                .scaleEffect(scale, anchor: .center)
                .frame(width: W, height: H)
                .overlay(Rectangle().stroke(Self.borderColor, lineWidth: 1))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Self.surroundColor)
                .onChange(of: geo.size, initial: true) { _, size in
                    shell.engine.renderer.updateScale(for: size)
                }
        }
        .frame(minWidth: CGFloat(LOGICAL_WIDTH), minHeight: CGFloat(LOGICAL_HEIGHT))
        .background(Self.surroundColor)
        .onHover { hovering in
            // Hide the cursor only while it is inside the game window.
            // In windowed mode this lets the cursor reappear over the macOS
            // menu bar, dock, or other apps as expected.  In full-screen mode
            // the game view fills the display so the cursor stays hidden while
            // playing and reappears on the pull-down menu bar trigger.
            if hovering { NSCursor.hide() } else { NSCursor.unhide() }
        }
        .onAppear {
            shell.onToggleSpriteDebug = { appState.showSpriteDebug.toggle() }
            shell.onToggleSoundDebug  = { appState.showSoundDebug.toggle()  }
            shell.start()
        }
        .onDisappear {
            NSCursor.unhide()   // safety: ensure cursor is always restored on exit
            shell.stop()
        }
        .onChange(of: appState.clearHighScoresRequested) { _, requested in
            if requested {
                appState.clearHighScoresRequested = false
                showClearAlert = true
            }
        }
        .alert("Clear High Scores?", isPresented: $showClearAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) { shell.clearHighScores() }
        } message: {
            Text("This will reset the leaderboard to default scores. This cannot be undone.")
        }
    }

    // MARK: - Phase router (all views at logical 512×342)

    @ViewBuilder
    private var mainContent: some View {
        switch shell.phase {

        case .attract:
            attractContent

        case .wipingToGame(let y):
            ScanlineWipe(wipeY: y) {
                attractContent
            } incoming: {
                gameCanvas
            }

        case .game:
            gameCanvas

        case .highScoreEntry(let score, let wave, let rank):
            HighScoreEntryScreen(
                score:      score,
                wave:       wave,
                rank:       rank,
                entryState: shell.entryState,
                tick:       shell.entryDisplayTick
            )

        case .wipingToTable(let y):
            ScanlineWipe(wipeY: y) {
                // Outgoing: entry screen frozen (entryState not ticking during wipe)
                HighScoreEntryScreen(
                    score:      shell.engine.lastScore,
                    wave:       shell.engine.lastWave,
                    rank:       (shell.store.recentlyInsertedIndex ?? 0) + 1,
                    entryState: shell.entryState,
                    tick:       shell.entryDisplayTick
                )
            } incoming: {
                HighScoreTableScreen(store: shell.store, tick: 0)
            }

        case .highScoreTable(let t):
            HighScoreTableScreen(store: shell.store, tick: t)

        case .wipingGameToAttract(let y):
            ScanlineWipe(wipeY: y) {
                gameCanvas          // frozen — engine stopped, currentFrame static
            } incoming: {
                attractContent
            }

        case .wipingTableToAttract(let y):
            ScanlineWipe(wipeY: y) {
                HighScoreTableScreen(store: shell.store, tick: 0)
            } incoming: {
                attractContent
            }
        }
    }

    // MARK: - Attract content (routes AttractCycle.phase internally)

    @ViewBuilder
    private var attractContent: some View {
        switch shell.attract.phase {
        case .showing(let screen):
            screenView(screen, tick: shell.attract.screenTick)
        case .wiping(let from, let frozenTick, let to, let y):
            ScanlineWipe(wipeY: y) {
                screenView(from, tick: frozenTick)
            } incoming: {
                screenView(to, tick: 0)
            }
        }
    }

    @ViewBuilder
    private func screenView(_ screen: AttractScreen, tick: Int) -> some View {
        switch screen {
        case .title:      TitleScreen(store: shell.store, tick: tick)
        case .highScores: HighScoreTableScreen(store: shell.store, tick: tick)
        case .howToPlay:  HowToPlayScreen(tick: tick)
        }
    }

    // MARK: - Game canvas (logical 512×342; scaleEffect handles magnification)

    @ViewBuilder
    private var gameCanvas: some View {
        Canvas { ctx, _ in
            if let img = shell.engine.renderer.currentFrame {
                ctx.draw(
                    Image(img, scale: 1, label: Text("")),
                    in: CGRect(x: 0, y: 0,
                               width:  CGFloat(LOGICAL_WIDTH),
                               height: CGFloat(LOGICAL_HEIGHT))
                )
            }
            if shell.engine.hyperspaceIconRed, let icon = AppShellView.redShipIcon {
                ctx.draw(
                    Image(icon, scale: 1, label: Text("")),
                    in: CGRect(x: CGFloat(Self.hudIconLogicalX),
                               y: CGFloat(Self.hudIconLogicalY),
                               width: 8, height: 10)
                )
            }
        }
        .frame(width: CGFloat(LOGICAL_WIDTH), height: CGFloat(LOGICAL_HEIGHT))
    }
}

// MARK: - Preview

#Preview {
    AppShellView()
        .environment(AppState())
}

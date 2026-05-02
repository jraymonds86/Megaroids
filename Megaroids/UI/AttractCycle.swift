// UI/AttractCycle.swift
// Attract-mode screen sequencer — title → high scores → how to play → repeat.
// Owns screen order, tick counter, auto-advance, and wipe triggers.
// AppShell drives it at 60 Hz via tick() and routes key events via handleAnyKey().

import Foundation

// MARK: - Attract screen identity

enum AttractScreen: Equatable {
    case title
    case highScores
    case howToPlay
}

// MARK: - Attract phase

enum AttractPhase: Equatable {
    /// A screen is actively displayed.
    case showing(AttractScreen)
    /// A scanline wipe is running between two screens.
    /// `frozenTick` is the tick the outgoing screen was frozen at.
    case wiping(from: AttractScreen, frozenTick: Int, to: AttractScreen, wipeY: CGFloat)
}

// MARK: - Timing constants

let WIPE_SPEED:         Int = 8    // logical pixels the wipe line advances per tick
let TITLE_DURATION:     Int = 300  // 5 s
let SCORES_DURATION:    Int = 480  // 8 s
let HOW_TO_DURATION:    Int = 480  // 8 s

// MARK: - AttractCycle

@Observable
final class AttractCycle {

    private(set) var phase: AttractPhase = .showing(.title)
    /// Ticks elapsed since the current screen became active.
    /// Reset to 0 at every screen transition (after the wipe completes).
    private(set) var screenTick: Int = 0

    /// Set true when any key is pressed on the title screen.
    /// AppShell reads this, starts the game, then calls resetGameStart().
    private(set) var wantsGameStart: Bool = false

    // -------------------------------------------------------------------------
    // MARK: - 60 Hz driver
    // -------------------------------------------------------------------------

    func tick() {
        switch phase {
        case .showing(let screen):
            screenTick += 1
            if screenTick >= duration(of: screen) {
                beginWipe(from: screen)
            }

        case .wiping(let from, let frozen, let to, var y):
            y += CGFloat(WIPE_SPEED)
            if y >= CGFloat(LOGICAL_HEIGHT) {
                phase     = .showing(to)
                screenTick = 0
            } else {
                phase = .wiping(from: from, frozenTick: frozen, to: to, wipeY: y)
            }
        }
    }

    // -------------------------------------------------------------------------
    // MARK: - Key routing
    // -------------------------------------------------------------------------

    /// Called by AppShell whenever any key is pressed during the attract cycle.
    func handleAnyKey() {
        switch phase {
        case .showing(.title):
            wantsGameStart = true
        case .showing(.highScores), .showing(.howToPlay):
            // Skip to next screen immediately.
            if case .showing(let screen) = phase { beginWipe(from: screen) }
        case .wiping:
            break   // no input during a wipe
        }
    }

    func resetGameStart() { wantsGameStart = false }

    // -------------------------------------------------------------------------
    // MARK: - State queries (convenience for AppShell rendering)
    // -------------------------------------------------------------------------

    /// The screen currently being displayed (or the *incoming* screen during a wipe).
    var activeScreen: AttractScreen {
        switch phase {
        case .showing(let s):              return s
        case .wiping(_, _, let to, _):     return to
        }
    }

    /// True while a scanline wipe is running.
    var isWiping: Bool {
        if case .wiping = phase { return true }
        return false
    }

    /// Wipe line position (0 = not started, 342 = complete).
    var wipeY: CGFloat {
        if case .wiping(_, _, _, let y) = phase { return y }
        return 0
    }

    /// The screen frozen behind the wipe beam (outgoing).
    var wipeOutgoing: AttractScreen? {
        if case .wiping(let from, _, _, _) = phase { return from }
        return nil
    }

    /// The tick the outgoing screen was frozen at (for static rendering).
    var wipeFrozenTick: Int {
        if case .wiping(_, let t, _, _) = phase { return t }
        return screenTick
    }

    // -------------------------------------------------------------------------
    // MARK: - External reset
    // -------------------------------------------------------------------------

    /// Jump to a specific screen (e.g. after a post-game flow completes).
    func reset(to screen: AttractScreen = .title) {
        phase      = .showing(screen)
        screenTick = 0
    }

    // -------------------------------------------------------------------------
    // MARK: - Private
    // -------------------------------------------------------------------------

    private func beginWipe(from screen: AttractScreen) {
        phase = .wiping(from: screen, frozenTick: screenTick,
                        to: nextScreen(after: screen), wipeY: 0)
    }

    private func nextScreen(after screen: AttractScreen) -> AttractScreen {
        switch screen {
        case .title:      return .highScores
        case .highScores: return .howToPlay
        case .howToPlay:  return .title
        }
    }

    private func duration(of screen: AttractScreen) -> Int {
        switch screen {
        case .title:      return TITLE_DURATION
        case .highScores: return SCORES_DURATION
        case .howToPlay:  return HOW_TO_DURATION
        }
    }
}

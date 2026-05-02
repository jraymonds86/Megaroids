// Game/GameEngine.swift
// Central game-loop driver and state machine.
//
// Responsibilities:
//   • Owns the GameRenderer (back buffer + CGImage pipeline)
//   • Drives a 60 Hz Timer; each tick: clear → update → draw → commit
//   • Maintains the top-level GameState (title / game / paused)
//   • Owns the NSEvent key monitor; polled once per tick
//   • Owns the Ship instance; calls ship.update(keys:) and ship.draw(into:)
//
// Architecture notes:
//   • @MainActor — game logic and rendering run entirely on the main thread,
//     matching the original single-threaded Mac game and keeping SwiftUI safe.
//   • Timer is added to RunLoop in .common mode so it fires during resize/menus.
//   • NSEvent monitors fire on the main thread; MainActor.assumeIsolated is safe.
//   • Audio will run on a dedicated thread (SoundEngine — future); no shared state.

import Foundation
import AppKit

// MARK: - GameState

enum GameState {
    case title      // title / menu screen
    case game       // active play
    case paused     // game paused; frame frozen
}

// MARK: - Key codes  (US layout)

private enum KC {
    // Primary controls (original Megaroids mapping)
    static let z:          UInt16 = 6
    static let x:          UInt16 = 7
    static let slash:      UInt16 = 44   // / key (thrust)
    static let space:      UInt16 = 49   // hyperspace
    static let p:          UInt16 = 35   // pause
    static let one:        UInt16 = 18   // '1' — start game from title

    // Alternate controls (easter-egg mapping — not documented in-game)
    // Arrow keys: Left = rotate left, Right = rotate right, Up = thrust
    static let leftArrow:  UInt16 = 123
    static let rightArrow: UInt16 = 124
    static let upArrow:    UInt16 = 126
    // WASD: A = rotate left, S = rotate right, W = thrust
    static let a:          UInt16 = 0
    static let s:          UInt16 = 1
    static let w:          UInt16 = 13

    /// Keys the game consumes entirely — returning nil from the monitor
    /// prevents them reaching the responder chain (which would cause the OS beep).
    static let gameKeys: Set<UInt16> = [
        z, x, slash, space, p, one,
        leftArrow, rightArrow, upArrow,
        a, s, w
    ]
}

// MARK: - GameEngine

@Observable
@MainActor
final class GameEngine {

    // MARK: Public

    /// Renderer exposed so the SwiftUI Canvas can observe currentFrame.
    let renderer = GameRenderer()

    /// Current top-level state.
    private(set) var state: GameState = .title

    // MARK: Private — audio

    private let soundEngine = SoundEngine()

    // MARK: Private — loop

    private var timer: Timer?

    /// Total ticks elapsed since last game start; wraps harmlessly at Int.max.
    private var tickCount: Int = 0

    // MARK: Private — game entities

    private var ship       = Ship()
    private var asteroids  = AsteroidManager()
    private var shots      = ShotManager()
    private var explosions = ExplosionManager()
    private var alien      = AlienShip()

    // MARK: Private — scoring

    /// Score as individual decimal digits. score[0] = ones, score[5] = hundred-thousands.
    private var score = [Int](repeating: 0, count: SCORE_DIGITS)
    /// Ships remaining (including the ship currently in play).
    private var shipsRemaining: Int = START_SHIPS
    /// Wave counter; increments each time the screen clears. Drives asteroid count.
    private var waveK: Int = 0
    /// All-time high score (in-memory; persisted via UserDefaults).
    private(set) var highScore: Int = 0
    /// Score and wave recorded at the moment the last game ended; read by AppShell.
    private(set) var lastScore: Int = 0
    private(set) var lastWave:  Int = 0
    /// Post-jump lockout counter. Counts down from HYPERSPACE_COOLDOWN_TICKS;
    /// hyperspace cannot activate while > 0. Per-life only; resets on death.
    private var hyperspace_cooldown: Int = 0

    /// True when the HUD ship icon should render red — either in transit/respawn
    /// (hyper_count > 0) or within the 15 s post-jump lockout.
    /// False when no ships remain (icon is not shown at all in that case).
    var hyperspaceIconRed: Bool {
        guard state == .game || state == .paused, shipsRemaining > 0 else { return false }
        return hyperspace_cooldown > 0   // red only during the 15 s post-jump lockout
    }

    // MARK: Private — game-over / done timer

    /// Counts down from DONE_TIME after the last ship dies; calls endGame() at 0.
    private var doneTimer: Int = 0
    /// Debounce flag for the '1' (start) key on the title screen.
    private var titleKeyConsumed: Bool = false

    // MARK: Private — heartbeat (Megaroids.c bump_count)

    /// Decrements by 20 each tick; triggers alternating LBUMP/HBUMP when ≤ 0.
    /// Reset to (alien.aCount + FAST_BUMP) after each beat — accelerates as alien
    /// approaches.
    private var bumpCount: Int = FAST_BUMP
    /// Toggles between lowBump and highBump on each heartbeat tick.
    private var bumpLow:   Bool = true

    // MARK: Private — keyboard

    /// Raw key codes currently held down.
    private var pressedKeys: Set<UInt16> = []
    /// True while either Shift key is held (used for fire).
    private var shiftDown: Bool = false
    /// Debounce flag for the pause key (P); resets when P is released.
    private var pauseKeyConsumed: Bool = false
    /// Debounce flag for the hyperspace key (Space); resets when key is released.
    /// Prevents re-triggering while the key is held after a transit completes.
    private var hyperKeyConsumed: Bool = false
    /// True during a death-respawn countdown; false during hyperspace transit.
    /// Mirrors Megaroids.c `safe` flag — controls whether no_room() hold applies.
    private var shipRespawnSafe: Bool = false

    private var keyDownMonitor: Any?
    private var keyUpMonitor: Any?
    private var flagsMonitor: Any?

    // -------------------------------------------------------------------------
    // MARK: - Lifecycle
    // -------------------------------------------------------------------------

    /// Start the 60 Hz timer, key monitoring, and audio engine.  Call from .onAppear.
    func start() {
        guard timer == nil else { return }

        // expandShips() is idempotent; also called at app launch.
        SpriteFactory.expandShips()

        soundEngine.start()
        startKeyMonitoring()

        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated { self.step() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t

        logger.log("GameEngine started", level: .info)
    }

    /// Invalidate the timer, remove key monitors, and stop audio.  Call from .onDisappear.
    func stop() {
        timer?.invalidate()
        timer = nil
        stopKeyMonitoring()
        soundEngine.stop()
        logger.log("GameEngine stopped", level: .info)
    }

    // -------------------------------------------------------------------------
    // MARK: - Per-tick pipeline  (called by Timer)
    // -------------------------------------------------------------------------

    fileprivate func step() {
        tickCount &+= 1

        renderer.clear()

        switch state {
        case .title:
            updateTitle()
            drawTitle()
        case .game:
            updateGame()
            drawGame()
        case .paused:
            // No logic update while paused; re-draw the last game frame.
            drawGame()
            handlePauseKey()  // still allow un-pausing
        }

        renderer.commit()
    }

    // -------------------------------------------------------------------------
    // MARK: - Title state
    // -------------------------------------------------------------------------

    private func updateTitle() {
        let oneDown = pressedKeys.contains(KC.one)
        if oneDown, !titleKeyConsumed {
            titleKeyConsumed = true
            beginGame()
        } else if !oneDown {
            titleKeyConsumed = false
        }
    }

    private func drawTitle() {
        // Title screen rendering is handled by the AttractCycle / AppShell layer.
    }

    // -------------------------------------------------------------------------
    // MARK: - Game state
    // -------------------------------------------------------------------------

    private func updateGame() {
        // Done timer: counts down (DONE_TIME ticks) after the last ship dies.
        // World keeps moving (shots, asteroids, explosions, alien) so the screen
        // doesn't freeze; only the ship (isAlive=false) and new-wave logic are skipped.
        if doneTimer > 0 {
            doneTimer -= 1
            if doneTimer == 0 { endGame(); return }
            shots.update()
            asteroids.update()
            let shipIsDead = true
            for pt in asteroids.pendingExplosions {
                explosions.start(x: pt.x, y: pt.y, shipDead: shipIsDead)
                soundEngine.play(.explosion)
            }
            if alien.aCount == 0 {
                if alien.update(shipX: CENTERX, shipY: CENTERY, shots: &shots) != nil {
                    soundEngine.stopSaucerLoop()
                }
            }
            explosions.update()
            return
        }

        handlePauseKey()
        guard state == .game else { return }

        // Game-over detection: intercept the moment the last death countdown expires.
        // ship.update() would revive the ship at CENTERX/CENTERY — block that.
        if shipsRemaining == 0, ship.isAlive, ship.hyper_count == 1 {
            ship.isAlive = false
            soundEngine.stopThrustLoop()
            doneTimer = DONE_TIME
            return
        }

        // Ship physics
        let keys = makeShipKeys()

        // Hyperspace cooldown countdown (per-tick, independent of hyper_count).
        if hyperspace_cooldown > 0 { hyperspace_cooldown -= 1 }

        // Hyperspace debounce: clear consumed flag when Space is released.
        if !keys.hyperspace { hyperKeyConsumed = false }

        // no_room() respawn hold (Megaroids.c no_room() + safe flag).
        // While counting down from a death (shipRespawnSafe == true), hold at
        // hyper_count == 1 if any asteroid is within MIN_ROOM of the spawn point
        // or the alien is currently on screen.  Setting hyper_count = 2 lets
        // ship.update() decrement it back to 1 — it never reaches 0 until clear.
        if shipRespawnSafe, shipsRemaining > 0, ship.isAlive, ship.hyper_count == 1 {
            if asteroids.isSpawnBlocked(x: CENTERX, y: CENTERY) || alien.aCount == 0 {
                ship.hyper_count = 2
                logger.log("Respawn blocked — no_room() or alien on screen; holding", level: .debug)
            }
        }

        ship.update(keys: keys)

        // Thrust sound — loop while engine is firing, drain to silence on release.
        if ship.isAlive && ship.hyper_count == 0 && ship.thrustActive {
            soundEngine.startThrustLoop()
        } else {
            soundEngine.stopThrustLoop()
        }

        // Hyperspace trigger (edge-triggered, after ship physics).
        // Megaroids.c draw_ship(): spacebar is checked at the END of the function,
        // after movement and collision.  We match by triggering after ship.update().
        // safe = false: no clearance check on arrival.
        if ship.isAlive, ship.hyper_count == 0, hyperspace_cooldown == 0,
           keys.hyperspace, !hyperKeyConsumed {
            hyperKeyConsumed    = true
            hyperspace_cooldown = HYPERSPACE_COOLDOWN_TICKS   // 15 s post-jump lockout
            shipRespawnSafe     = false
            let hx = random() % 480
            let hy = random() % 310
            ship.shipx  = hx << 8
            ship.shipy  = hy << 8
            ship.shipxv = 0
            ship.shipyv = 0

            // Transit duration is now driven by hyperspace.mp3 completion rather
            // than a fixed HYPER_TIME tick count.  Set a generous ceiling (600 ticks
            // / 10 s) so hyper_count never naturally reaches 0 before the audio
            // finishes.  The completion callback cuts the countdown short by forcing
            // hyper_count = 1, which ship.update() then decrements to 0 next tick.
            // If playback fails to load, playHyperspace() calls onFinished immediately
            // and the ship reappears after the 10 s ceiling — a safe fallback.
            ship.hyper_count = 600
            soundEngine.playHyperspace { [weak self] in
                guard let self, self.state == .game else { return }
                // Guard against a death-respawn that started while in transit.
                if self.ship.isAlive, self.ship.hyper_count > 0, !self.shipRespawnSafe {
                    self.ship.hyper_count = 1   // reappears on the very next tick
                    logger.log("Hyperspace audio complete — ship reappears next tick", level: .debug)
                }
            }
            logger.log("Hyperspace triggered → (\(hx), \(hy))", level: .info)
        }

        // Hyperspace blocked feedback: play no_hyperspace.wav when Space is pressed
        // during the post-jump cooldown.  hyperKeyConsumed provides edge-triggering
        // so the sound fires once per key press, not once per tick.  Re-pressing
        // Space cancels any in-progress play and restarts it from the beginning.
        // Guard: ship must be visible and active (not in transit or death respawn).
        if ship.isAlive, ship.hyper_count == 0, hyperspace_cooldown > 0,
           keys.hyperspace, !hyperKeyConsumed {
            hyperKeyConsumed = true
            soundEngine.playNoHyperspace()
        }

        // Shots: fire check then physics
        if ship.isAlive, ship.hyper_count == 0 {
            let fired = shots.tryFire(
                fireKeyDown: keys.fire,
                shipX:    ship.intshipx,
                shipY:    ship.intshipy,
                rot_pos:  ship.rot_pos,
                rot_posy: (ship.rot_pos - 4) & 15,
                shipxv:   ship.shipxv,
                shipyv:   ship.shipyv
            )
            if fired { soundEngine.play(.shot) }           // polyphonic: no priority check
        }
        shots.update()

        // Asteroid physics (draw happens in drawGame via drawAll).
        asteroids.update()

        // Apply any score earned this tick from asteroid deaths.
        if asteroids.pendingScore > 0 {
            addPoints(asteroids.pendingScore)
        }
        // Forward asteroid death explosions to the explosion pool.
        let shipIsDead = ship.hyper_count > 0
        for pt in asteroids.pendingExplosions {
            explosions.start(x: pt.x, y: pt.y, shipDead: shipIsDead)
            soundEngine.play(.explosion)                // polyphonic: no priority check
        }

        // Alien ship tick (countdown + spawn when aCount reaches 0)
        alien.tick(waveK: waveK)

        // Alien ship update (movement + shot + frame) when present
        if alien.aCount == 0 {
            // Saucer drone: start/continue looping on the saucer's dedicated channel.
            // startSaucerLoop() is idempotent — fast no-op when already looping.
            // polyphonic: saucer loops independently; other sounds are not blocked.
            soundEngine.startSaucerLoop(alien.isLittle ? .littleSaucer : .bigSaucer)

            if let result = alien.update(
                shipX: ship.intshipx,
                shipY: ship.intshipy,
                shots: &shots
            ) {
                // Alien was killed or exited this tick — stop the drone.
                soundEngine.stopSaucerLoop()
                if result.score > 0 {
                    addPoints(result.score)
                    let shipIsDead = ship.hyper_count > 0
                    explosions.start(x: result.x, y: result.y, shipDead: shipIsDead)
                    soundEngine.play(.explosion)        // polyphonic: no priority check
                }
            } else {
                // Alien fired a shot this tick.
                if alien.firedThisTick { soundEngine.play(.shot) } // polyphonic: no priority check
            }
        } else {
            // Alien not on screen — ensure any lingering drone is stopped.
            // stopSaucerLoop() is a fast no-op when saucerLoopID is already nil.
            soundEngine.stopSaucerLoop()
        }

        // ── Shot / asteroid collision ─────────────────────────────────────────
        // Megaroids.c draw_shots() calls hit(sptr->x, sptr->y, ...) after each
        // shot moves.  hit() walks the asteroid list; if the shot's pixel falls
        // inside a bounding box it sets life_count=2 (marks for death) and
        // returns TRUE.  We kill the shot immediately (lifeCount = 0).
        for i in 0..<NUMSHOTS {
            guard shots.pool[i].lifeCount > 1 else { continue }
            if asteroids.testShotHit(x: shots.pool[i].x, y: shots.pool[i].y) != nil {
                shots.pool[i].lifeCount = 0
            }
        }

        // ── Player shot / alien collision ─────────────────────────────────────
        // Megaroids.c hit(): player shots (alien_shot == FALSE) also check the alien.
        for i in 0..<NUMSHOTS {
            guard shots.pool[i].lifeCount > 1 else { continue }
            if alien.testPlayerShotHit(px: shots.pool[i].x, py: shots.pool[i].y) {
                alien.isDead = true
                shots.pool[i].lifeCount = 0
                break
            }
        }

        // ── Alien shot / ship collision ───────────────────────────────────────
        // Megaroids.c hit(): alien_shot == TRUE → check player ship bounding box.
        if ship.isAlive, ship.hyper_count == 0 {
            let aShot = shots.pool[NUMSHOTS]
            if aShot.lifeCount > 1 {
                if AlienShip.testAlienShotHit(
                    px: aShot.x, py: aShot.y,
                    shipX: ship.intshipx, shipY: ship.intshipy
                ) {
                    shots.pool[NUMSHOTS].lifeCount = 0
                    // Kill the ship the same way an asteroid hit does.
                    ship.hyper_count    = DEAD_TIME
                    hyperspace_cooldown = 0           // reset lockout on death
                    shipRespawnSafe     = true        // safe respawn at center
                    ship.rot_pos        = 0           // Megaroids.c: rot_pos = 0 on death
                    let sx = ship.intshipx; let sy = ship.intshipy
                    ship.shipx  = CENTERX << 8 | 255
                    ship.shipy  = CENTERY << 8 | 255
                    ship.shipxv = 0; ship.shipyv = 0
                    shipsRemaining = max(0, shipsRemaining - 1)
                    explosions.start(x: sx + SCENTER,     y: sy + (SCENTER - 7), shipDead: true)
                    explosions.start(x: sx + SCENTER + 6, y: sy + (SCENTER + 4), shipDead: true)
                    explosions.start(x: sx + SCENTER - 6, y: sy + (SCENTER + 4), shipDead: true)
                    soundEngine.play(.explosion)        // polyphonic: no priority check
                    logger.log("Ship killed by alien shot; \(shipsRemaining) ships remaining", level: .info)
                }
            }
        }

        // ── Asteroid / alien collision ────────────────────────────────────────
        // Megaroids.c draw_meteors(): checks every asteroid vs alien bounding box.
        if alien.aCount == 0 {
            for ast in asteroids.pool where ast.lifeCount > 1 {
                if alien.testAsteroidHit(ax: ast.x, ay: ast.y, aHeight: ast.height) {
                    alien.isDead = true
                    break
                }
            }
        }

        // ── Ship / asteroid collision ─────────────────────────────────────────
        // Megaroids.c draw_ship() checks three rotation-specific corner pixels
        // via check_dot() + hit().  check_dot reads the back buffer to detect
        // whether a white pixel is present, then hit() confirms via bounding box
        // and kills the asteroid.  We skip the pixel-read step and call
        // testShotHit() directly — same bounding-box logic, same asteroid kill.
        //
        // Check points (Megaroids.c):
        //   check1x[rot_pos]+intshipx,  check1x[rot_posy]+intshipy
        //   check2x[rot_pos]+intshipx,  check2x[rot_posy]+intshipy
        //   check3x[rot_pos]+intshipx,  check3x[rot_posy]+intshipy
        if ship.isAlive, ship.hyper_count == 0 {
            let rpy = (ship.rot_pos - 4) & 15
            let pts: [(x: Int, y: Int)] = [
                (check1x[ship.rot_pos] + ship.intshipx, check1x[rpy] + ship.intshipy),
                (check2x[ship.rot_pos] + ship.intshipx, check2x[rpy] + ship.intshipy),
                (check3x[ship.rot_pos] + ship.intshipx, check3x[rpy] + ship.intshipy),
            ]
            for pt in pts {
                if asteroids.testShotHit(x: pt.x, y: pt.y) != nil {
                    // Megaroids.c: hyper_count = DEAD_TIME; safe = TRUE; reset pos.
                    ship.hyper_count    = DEAD_TIME
                    hyperspace_cooldown = 0           // reset lockout on death
                    shipRespawnSafe     = true        // safe respawn at center
                    ship.rot_pos        = 0           // Megaroids.c: rot_pos = 0 on death
                    let sx = ship.intshipx
                    let sy = ship.intshipy
                    ship.shipx  = CENTERX << 8 | 255
                    ship.shipy  = CENTERY << 8 | 255
                    ship.shipxv = 0
                    ship.shipyv = 0
                    shipsRemaining = max(0, shipsRemaining - 1)
                    // Megaroids.c draw_ship(): three simultaneous explosions spread
                    // across the ship sprite when the ship dies.
                    //   start_explosion(i + SCENTER,   j + (SCENTER - 7))
                    //   start_explosion(i + SCENTER+6, j + (SCENTER + 4))
                    //   start_explosion(i + SCENTER-6, j + (SCENTER + 4))
                    explosions.start(x: sx + SCENTER,     y: sy + (SCENTER - 7), shipDead: true)
                    explosions.start(x: sx + SCENTER + 6, y: sy + (SCENTER + 4), shipDead: true)
                    explosions.start(x: sx + SCENTER - 6, y: sy + (SCENTER + 4), shipDead: true)
                    soundEngine.play(.explosion)        // polyphonic: no priority check
                    logger.log("Ship killed; \(shipsRemaining) ships remaining", level: .info)
                    break
                }
            }
        }

        // Explosion animation tick
        explosions.update()

        // Wave complete check.
        if asteroids.isEmpty {
            beginWave()
        }

        // Heartbeat (Megaroids.c bump_count).
        // Decrements by 20 each tick; fires LBUMP/HBUMP alternately when ≤ 0.
        // Reset to (alien.aCount + FAST_BUMP) — tempo accelerates as alien nears.
        //
        // Bump sounds are suppressed while the saucer is on screen (alien.aCount==0).
        // This restores the original Megaroids.c single-channel priority behaviour:
        // the saucer drone (priority 4/5) blocked bump sounds (priority 0/1).
        // In the polyphonic engine bumps would otherwise mix audibly with the drone.
        bumpCount -= 20
        if bumpCount <= 0 {
            if alien.aCount != 0 {   // alien not on screen — safe to play bump
                soundEngine.play(bumpLow ? .lowBump : .highBump) // polyphonic: no priority check
            }
            bumpLow   = !bumpLow
            bumpCount = alien.aCount + FAST_BUMP
        }
    }

    private func drawGame() {
        // Asteroids (safe to call while paused too)
        asteroids.drawAll(into: &renderer.backBuffer)

        // Ship (drawn on top of asteroids)
        ship.draw(into: &renderer.backBuffer)

        // Shots
        shots.drawAll(into: &renderer.backBuffer)

        // Explosions (drawn on top of asteroids and ship)
        explosions.drawAll(into: &renderer.backBuffer)

        // Alien ship (drawn on top of asteroids; below explosions)
        if alien.aCount == 0 {
            alien.draw(into: &renderer.backBuffer)
        }

        // HUD — score digits and ships remaining
        drawHUD(into: &renderer.backBuffer)
    }

    // -------------------------------------------------------------------------
    // MARK: - HUD
    // -------------------------------------------------------------------------

    /// Draw the score digits and ships-remaining count into the back buffer.
    ///
    /// Position from Megaroids.c draw_score() assembly:
    ///   adda #4*64, A0  → row 4 (0-indexed from top)
    ///   addq #1, A0     → 1 byte = 8 pixels right → x = 8
    ///
    /// Six digits, each 8 px wide × 9 rows tall, drawn MSB→LSB left-to-right
    /// (score[5] first, score[0] last) at x = 8, 16, 24, 32, 40, 48, y = 4.
    ///
    /// Ships remaining: small_ship icon at x=1, y=4; digit count immediately
    /// to its right at x=9, y=4 — placed to the LEFT of the score block.
    /// (The score block starts at x=8 + SCORE_DIGITS*8 + gap from right edge.)
    private func drawHUD(into buffer: inout [UInt16]) {
        let scoreY  = 4
        let scoreX0 = 8   // leftmost score digit column (from draw_score assembly)

        // ── Score digits (MSB first) ─────────────────────────────────────────
        for i in 0..<SCORE_DIGITS {
            let digitValue = score[SCORE_DIGITS - 1 - i]   // score[5]…score[0]
            SpriteRenderer.drawGlyph8(
                into:       &buffer,
                data:       digits,
                startIndex: digitValue * 9,
                rowCount:   9,
                x:          scoreX0 + i * 8,
                y:          scoreY
            )
        }

        // ── Ships remaining: icon + count ────────────────────────────────────
        // Icon not rendered when all ships are lost.
        if shipsRemaining > 0 {
            let livesX = scoreX0 + SCORE_DIGITS * 8 + 8   // 8-px gap after score
            SpriteRenderer.drawGlyph8(
                into:       &buffer,
                data:       small_ship,
                startIndex: 0,
                rowCount:   10,
                x:          livesX,
                y:          scoreY
            )
            let livesDigit = max(0, min(9, shipsRemaining))
            SpriteRenderer.drawGlyph8(
                into:       &buffer,
                data:       digits,
                startIndex: livesDigit * 9,
                rowCount:   9,
                x:          livesX + 8,
                y:          scoreY
            )
        }

        // ── Wave indicator (top-right) ────────────────────────────────────────
        // Wave indicator: [small_meteor icon] [wave digit(s)], right-aligned at x=504.
        // Ones digit at x=496; tens digit (wave ≥ 10) at x=488.
        // Meteor icon (16 px wide): 4 px gap left of the leftmost digit slot.
        let waveVal   = min(99, waveK)
        let onesDigit = waveVal % 10
        let tensDigit = waveVal / 10
        let twoDigits = waveVal >= 10

        SpriteRenderer.drawGlyph8(
            into: &buffer, data: digits,
            startIndex: onesDigit * 9, rowCount: 9,
            x: 496, y: scoreY
        )
        if twoDigits {
            SpriteRenderer.drawGlyph8(
                into: &buffer, data: digits,
                startIndex: tensDigit * 9, rowCount: 9,
                x: 488, y: scoreY
            )
        }
        // Meteor icon: 16 px wide, SMALLHEIGHT=11 rows, with shadow mask.
        let meteorX = twoDigits ? 468 : 476   // 4 px gap from leftmost digit
        SpriteRenderer.drawSprite16WithShadow(
            into: &buffer,
            sprite: small_meteor, shadow: small_shadowmask,
            startIndex: 0, rowCount: SMALLHEIGHT,
            x: meteorX, y: scoreY
        )
    }

    // -------------------------------------------------------------------------
    // MARK: - Ship key helpers
    // -------------------------------------------------------------------------

    /// Build the ShipKeys snapshot from current hardware state.
    /// Primary keys: Z/X// Space  (original Megaroids mapping)
    /// Alternate keys: arrow Left/Right/Up and A/S/W  (undocumented easter egg)
    private func makeShipKeys() -> ShipKeys {
        ShipKeys(
            rotateLeft:  pressedKeys.contains(KC.z)
                      || pressedKeys.contains(KC.leftArrow)
                      || pressedKeys.contains(KC.a),
            rotateRight: pressedKeys.contains(KC.x)
                      || pressedKeys.contains(KC.rightArrow)
                      || pressedKeys.contains(KC.s),
            thrust:      pressedKeys.contains(KC.slash)
                      || pressedKeys.contains(KC.upArrow)
                      || pressedKeys.contains(KC.w),
            fire:        shiftDown,
            hyperspace:  pressedKeys.contains(KC.space)
        )
    }

    /// Handle the P key for pause/resume with edge-triggered debounce.
    private func handlePauseKey() {
        let pDown = pressedKeys.contains(KC.p)
        if pDown, !pauseKeyConsumed {
            pauseKeyConsumed = true
            if state == .game {
                pauseGame()
            } else if state == .paused {
                resumeGame()
            }
        } else if !pDown {
            pauseKeyConsumed = false
        }
    }

    // -------------------------------------------------------------------------
    // MARK: - Keyboard monitoring
    // -------------------------------------------------------------------------

    private func startKeyMonitoring() {
        keyDownMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            _ = MainActor.assumeIsolated {
                self?.pressedKeys.insert(event.keyCode)
            }
            // Return nil for game keys to consume the event and suppress the OS alert beep.
            // Return the event for all other keys so system shortcuts (Cmd+Q, Cmd+D…) work.
            return KC.gameKeys.contains(event.keyCode) ? nil : event
        }

        keyUpMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyUp) { [weak self] event in
            _ = MainActor.assumeIsolated {
                self?.pressedKeys.remove(event.keyCode)
            }
            return KC.gameKeys.contains(event.keyCode) ? nil : event
        }

        // Shift is a modifier key — tracked via flagsChanged, not keyDown/keyUp.
        // Always return the event; modifier events don't cause alert beeps.
        flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            _ = MainActor.assumeIsolated {
                self?.shiftDown = event.modifierFlags.contains(.shift)
            }
            return event
        }
    }

    private func stopKeyMonitoring() {
        if let m = keyDownMonitor { NSEvent.removeMonitor(m); keyDownMonitor = nil }
        if let m = keyUpMonitor   { NSEvent.removeMonitor(m); keyUpMonitor   = nil }
        if let m = flagsMonitor   { NSEvent.removeMonitor(m); flagsMonitor   = nil }
        pressedKeys.removeAll()
        shiftDown = false
    }

    // -------------------------------------------------------------------------
    // MARK: - State transitions  (called by sub-systems or key handlers)
    // -------------------------------------------------------------------------

    func beginGame() {
        // Flush any stale key state from a previous session.  pressedKeys can
        // contain phantom entries if key-down events arrived while GameEngine's
        // monitors were stopped (e.g. during attract / high-score-entry flow).
        // shiftDown is cleared for the same reason — flagsChanged is independent
        // of the keyDown/keyUp monitor lifecycle.
        pressedKeys.removeAll()
        shiftDown        = false

        tickCount        = 0
        waveK            = 0
        score            = [Int](repeating: 0, count: SCORE_DIGITS)
        shipsRemaining   = START_SHIPS
        bumpCount        = FAST_BUMP
        bumpLow          = true
        doneTimer        = 0
        titleKeyConsumed = true   // consumed the '1' that launched this game
        hyperKeyConsumed     = false
        hyperspace_cooldown  = 0
        shipRespawnSafe      = false
        asteroids.setup()
        asteroids.initMeteors(numBigs: waveBigCount(k: waveK))
        shots.reset()
        explosions.reset()
        alien.reset()
        ship.spawn()
        state = .game
        logger.log("State → .game", level: .info)
    }

    /// Start the next wave after the screen clears.
    private func beginWave() {
        waveK += 1
        asteroids.initMeteors(numBigs: waveBigCount(k: waveK))
        logger.log("Wave \(waveK) started (\(waveBigCount(k: waveK)) large asteroids)", level: .info)
    }

    /// Number of large asteroids for wave k.
    private func waveBigCount(k: Int) -> Int {
        if k <= 2      { return START_BIGS }
        else if k <= 4 { return START_BIGS + 1 }
        else           { return min(START_BIGS + 2, MAX_BIGS) }
    }

    // -------------------------------------------------------------------------
    // MARK: - Scoring
    // -------------------------------------------------------------------------

    /// Add `points` raw integer points to the digit-based score array.
    /// Carries upward: score[0]=ones, score[1]=tens, … score[5]=hundred-thousands.
    private func addPoints(_ points: Int) {
        let prev4 = score[4]
        var rem = points
        var i   = 0
        while rem > 0, i < SCORE_DIGITS {
            score[i] += rem % 10
            let carry = score[i] / 10
            score[i] %= 10
            rem = rem / 10 + carry
            i += 1
        }
        // Megaroids.c: increment score[4] (ten-thousands digit) awards an extra ship.
        if score[4] != prev4 {
            shipsRemaining += 1
            soundEngine.play(.newShip)                  // polyphonic: no priority check
            logger.log("Extra ship awarded; \(shipsRemaining) ships remaining", level: .info)
        }
        logger.log("Score: \(scoreAsInt())", level: .debug)
    }

    /// Current score as a plain integer (for logging / future HUD).
    private func scoreAsInt() -> Int {
        var total = 0; var mult = 1
        for d in score { total += d * mult; mult *= 10 }
        return total
    }

    func pauseGame() {
        guard state == .game else { return }
        state = .paused
        logger.log("State → .paused", level: .info)
    }

    func resumeGame() {
        guard state == .paused else { return }
        state = .game
        logger.log("State → .game (resumed)", level: .info)
    }

    func endGame() {
        soundEngine.stopSaucerLoop()
        soundEngine.stopThrustLoop()
        let finalScore = scoreAsInt()
        lastScore = finalScore
        lastWave  = waveK
        if finalScore > highScore { highScore = finalScore }
        titleKeyConsumed = false
        state = .title
        logger.log("State → .title (score: \(finalScore), wave: \(waveK), high: \(highScore))", level: .info)
    }
}

// Game/Ship.swift
// Player ship: position (fixed-point × 256), velocity, rotation (16 steps),
// thrust via addx[], flame animation, screen wrap, and 1-bit sprite draw.
//
// Drawing uses AND-only masking (no shadow mask).
//
// Usage:
//   var ship = Ship()
//   ship.spawn()              // at game start / respawn
//   ship.update(keys: keys)   // once per tick, inside updateGame()
//   ship.draw(into: &buffer)  // once per tick, inside drawGame()

import Foundation

// MARK: - ShipKeys

/// Polled key state passed to Ship.update(keys:) each tick.
/// Populated by GameEngine from its NSEvent key monitor.
struct ShipKeys {
    var rotateLeft:  Bool = false
    var rotateRight: Bool = false
    var thrust:      Bool = false
    var fire:        Bool = false
    var hyperspace:  Bool = false
}

// MARK: - Ship

struct Ship {

    // -------------------------------------------------------------------------
    // MARK: - State

    /// Fixed-point position (× 256).  Integer pixel = value >> 8.
    var shipx: Int = CENTERX << 8
    var shipy: Int = CENTERY << 8

    /// Fixed-point velocity (× 256).  Damped by friction each tick.
    var shipxv: Int = 0
    var shipyv: Int = 0

    /// Integer pixel position, recomputed from shipx/shipy each tick.
    private(set) var intshipx: Int = CENTERX
    private(set) var intshipy: Int = CENTERY

    /// Current rotation step: 0 = pointing up, increases clockwise (0–15).
    var rot_pos: Int = 0

    /// Counter for rate-limited rotation (resets to 0 when key released).
    /// rot_pos advances by one step every 4 ticks the key is held.
    var slow_rotate: Int = 0

    /// Flame animation counter (0–3, cycles while thrust is held).
    /// 0–1 → small flame sprite (f1ships); 2–3 → large flame sprite (f2ships).
    var slow_flame: Int = 0

    /// True iff thrust was active during the most recent update() call.
    /// Used by draw() to select the correct flame sprite.
    private(set) var thrustActive: Bool = false

    /// Hyperspace / respawn countdown in ticks.
    ///   0   = ship is visible and active.
    ///   > 0 = ship invisible; physics suspended; counts down to 0.
    var hyper_count: Int = 0

    /// False until spawn() is called; stays false after death.
    var isAlive: Bool = false

    // -------------------------------------------------------------------------
    // MARK: - Spawn

    /// Initialise (or re-initialise) the ship at the given pixel position.
    mutating func spawn(at x: Int = CENTERX, y: Int = CENTERY) {
        shipx        = x << 8
        shipy        = y << 8
        shipxv       = 0
        shipyv       = 0
        intshipx     = x
        intshipy     = y
        rot_pos      = 0
        slow_rotate  = 0
        slow_flame   = 0
        hyper_count  = 0
        thrustActive = false
        isAlive      = true
        logger.log("Ship spawned at (\(x), \(y))", level: .debug)
    }

    // -------------------------------------------------------------------------
    // MARK: - Per-tick update

    mutating func update(keys: ShipKeys) {
        guard isAlive else { return }

        // During hyperspace / respawn transit: count down, no movement or drawing.
        if hyper_count > 0 {
            hyper_count -= 1
            // Sync display state the moment the countdown reaches zero so that
            // draw() — which runs in the same tick immediately after update() —
            // uses the correct respawn position and no leftover thrust flame.
            if hyper_count == 0 {
                intshipx    = shipx >> 8
                intshipy    = shipy >> 8
                thrustActive = false
                slow_flame   = 0
            }
            return
        }

        // ── Rotation ──────────────────────────────────────────────────────────
        // Rate-limited: rot_pos advances by 1 step per 4 ticks while key is held.
        if keys.rotateLeft {
            slow_rotate += 1
            if slow_rotate & 3 == 0 { rot_pos = (rot_pos - 1) & 15 }
        } else if keys.rotateRight {
            slow_rotate += 1
            if slow_rotate & 3 == 0 { rot_pos = (rot_pos + 1) & 15 }
        } else {
            slow_rotate = 0
        }

        // ── Thrust ────────────────────────────────────────────────────────────
        // The y axis uses the same addx table but offset by −4 steps (90° lag):
        //   rot_pos=0 (up)   → addx[0]=0,  addx[(0−4)&15]=addx[12]=−16
        //   rot_pos=4 (right)→ addx[4]=16, addx[0]=0
        thrustActive = keys.thrust
        if keys.thrust {
            let rot_posy = (rot_pos - 4) & 15
            shipxv += addx[rot_pos]
            shipyv += addx[rot_posy]
            // Flame animation: advance counter, wrap at 4
            slow_flame += 1
            if slow_flame >= 4 { slow_flame = 0 }
        } else {
            slow_flame = 0
        }

        // ── Friction ──────────────────────────────────────────────────────────
        // Original C: v -= v>>7  (arithmetic right shift on a 16-bit signed int).
        // This is inherently asymmetric: any negative value yields -1 (friction
        // always acts), but positive values below 128 yield 0 (no friction).
        // Result: the ship drifts right/down indefinitely at low speed, while
        // left/up drift decays to zero — an observable asymmetry in the original.
        //
        // Fix: guarantee at least 1 unit of decay for small positive velocities
        // so the ship always decelerates to a full stop in any direction.
        let dx = shipxv >> 7
        shipxv -= dx != 0 ? dx : (shipxv > 0 ? 1 : 0)
        let dy = shipyv >> 7
        shipyv -= dy != 0 ? dy : (shipyv > 0 ? 1 : 0)

        // ── Position update ───────────────────────────────────────────────────
        shipx += shipxv
        shipy += shipyv
        intshipx = shipx >> 8
        intshipy = shipy >> 8

        // ── Screen wrap ───────────────────────────────────────────────────────
        // When the ship exits one edge it re-enters at the opposite side so its
        // bounding box is already partly on-screen before it becomes clippable.
        // The |255 sub-pixel offset ensures intshipx rounds correctly.
        if intshipx >= SCREEN_WIDTH  { shipx = (1 - SHEIGHT) << 8 | 255 }
        if intshipx <= -SHEIGHT      { shipx = (SCREEN_WIDTH  - 1) << 8  }
        if intshipy >= SCREEN_HEIGHT { shipy = (1 - SHEIGHT) << 8 | 255 }
        if intshipy <= -SHEIGHT      { shipy = (SCREEN_HEIGHT - 1) << 8  }

        // Recompute integer coords after any wrap
        intshipx = shipx >> 8
        intshipy = shipy >> 8
    }

    // -------------------------------------------------------------------------
    // MARK: - Draw

    func draw(into buffer: inout [UInt16]) {
        guard isAlive, hyper_count == 0 else { return }

        // Select sprite: no flame / small flame / large flame
        let shipData: [UInt16]
        if thrustActive {
            shipData = slow_flame < 2 ? f1ships[rot_pos] : f2ships[rot_pos]
        } else {
            shipData = ships[rot_pos]
        }

        // Single-pass AND masking; no shadow mask
        SpriteRenderer.drawSprite32(
            into: &buffer,
            data: shipData,
            startIndex: 0,
            rowCount: SFRAME_ROWS,
            x: intshipx,
            y: intshipy
        )
    }
}

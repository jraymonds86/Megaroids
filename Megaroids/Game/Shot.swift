// Game/Shot.swift
// Shot pool: player shots (indices 0–4) and alien shot (index 5).
//
// Source of truth: Megaroids.c fire logic and draw_shots().
//
// Per record:
//   x, y         — current pixel position (integer)
//   oldx, oldy   — previous position (stored but not used while we clear each frame)
//   addx, addy   — velocity in px/tick
//   lifeCount    — ticks remaining; 0 = inactive
//
// Player fires (Megaroids.c):
//   sptr->x = (shotaddx[rot_pos]<<1) + intshipx + SCENTER
//   sptr->y = (shotaddx[rot_posy]<<1) + intshipy + SCENTER
//   sptr->addx = shotaddx[rot_pos] + (shipxv>>8)
//   sptr->addy = shotaddx[rot_posy] + (shipyv>>8)
//
// Wrap (Megaroids.c draw_shots):
//   x &= 511            (power-of-2 mask — correct)
//   y: >= 342 → 0, < 0 → 340  (explicit; 341 is NOT a valid mask)
//
// Drawing:
//   draw_dot() body is an empty stub in Megaroids.c; actual Mac Toolbox call is lost.
//   We draw a 3×3 dot so shots are clearly visible at all integer scale factors.

import Foundation

// MARK: - ShotRecord

struct ShotRecord {
    var x:         Int = 0
    var y:         Int = 0
    var oldx:      Int = 0
    var oldy:      Int = 0
    var addx:      Int = 0
    var addy:      Int = 0
    var lifeCount: Int = 0   // 0 = inactive

    var isActive: Bool { lifeCount > 0 }
}

// MARK: - ShotManager

struct ShotManager {

    // MARK: Pool
    // Indices 0..<NUMSHOTS (0–4): player shots.
    // Index NUMSHOTS (5):         alien shot (managed externally by AlienShip).
    var pool = [ShotRecord](repeating: ShotRecord(), count: NUMSHOTS + 1)

    // MARK: Fire rate control
    // Counts how many consecutive ticks the fire key has been held.
    // 0 = key is up.  Resets to 0 the tick the key is released.
    private var heldTicks: Int = 0

    // MARK: - Reset

    mutating func reset() {
        for i in pool.indices { pool[i] = ShotRecord() }
        heldTicks = 0
    }

    // MARK: - Fire (player)

    /// Attempt to fire a player shot from the ship's current position.
    ///
    /// Fires on the initial key press and then automatically every
    /// `autoFireInterval` ticks while the key is held (auto-fire).
    /// The NUMSHOTS slot cap remains the hard limit on simultaneous shots —
    /// if all slots are occupied the trigger is silently skipped.
    ///
    /// - Parameters:
    ///   - fireKeyDown: current state of the fire key this tick
    ///   - shipX/Y:     integer ship pixel position
    ///   - rot_pos:     current ship rotation (0–15)
    ///   - rot_posy:    y-rotation index = (rot_pos − 4) & 15
    ///   - shipxv/yv:   ship fixed-point velocity (×256); >> 8 gives px/tick contribution
    /// - Returns: `true` if a shot was actually fired this tick (for sound trigger).
    @discardableResult
    mutating func tryFire(
        fireKeyDown: Bool,
        shipX: Int, shipY: Int,
        rot_pos: Int, rot_posy: Int,
        shipxv: Int, shipyv: Int
    ) -> Bool {
        // Auto-fire interval: ticks between repeat shots while key is held.
        // At 60 Hz this is ~6 shots/second — matches SHOT_LIFE (≈53 ticks) and
        // NUMSHOTS (5) so sustained fire keeps all slots cycling without bursting.
        let autoFireInterval = 10

        guard fireKeyDown else {
            heldTicks = 0
            return false
        }
        heldTicks += 1

        // Fire on the first tick the key is pressed, then every autoFireInterval ticks.
        guard heldTicks == 1 || heldTicks % autoFireInterval == 0 else { return false }

        // Find a free player slot (0..<NUMSHOTS).
        guard let slot = (0..<NUMSHOTS).first(where: { !pool[$0].isActive }) else {
            return false   // all player slots busy
        }

        // Spawn position: ship center + 2× the shot velocity direction.
        // Megaroids.c: sptr->x = (shotaddx[rot_pos]<<1) + intshipx + SCENTER
        //              sptr->y = (shotaddx[rot_posy]<<1) + intshipy + SCENTER
        let sx = (shotaddx[rot_pos]  << 1) + shipX + SCENTER
        let sy = (shotaddx[rot_posy] << 1) + shipY + SCENTER

        // Velocity = shot table + ship velocity contribution (fixed-point >> 8).
        // Megaroids.c: sptr->addx = shotaddx[rot_pos] + (shipxv>>8)
        //              sptr->addy = shotaddx[rot_posy] + (shipyv>>8)
        let vx = shotaddx[rot_pos]  + (shipxv >> 8)
        let vy = shotaddx[rot_posy] + (shipyv >> 8)

        pool[slot] = ShotRecord(
            x:         sx,
            y:         sy,
            oldx:      sx,
            oldy:      sy,
            addx:      vx,
            addy:      vy,
            lifeCount: SHOT_LIFE
        )
        logger.log("Shot fired: slot \(slot), vel (\(vx),\(vy))", level: .debug)
        return true
    }

    // MARK: - Per-tick update (physics)

    /// Advance all active shots by one tick.  Does not draw.
    /// Returns indices of shots that expired this tick (for collision / cleanup callers).
    mutating func update() {
        for i in pool.indices where pool[i].isActive {
            pool[i].oldx = pool[i].x
            pool[i].oldy = pool[i].y

            pool[i].x += pool[i].addx
            pool[i].y += pool[i].addy

            // Wrap at screen edges.
            // Megaroids.c draw_shots():
            //   x &= 511                   — power-of-2 mask, wraps correctly
            //   if (y >= 342) y = 0;
            //   else if (y < 0) y = 340;   — explicit; 341 is NOT a valid bitmask
            pool[i].x &= 511
            if      pool[i].y >= SCREEN_HEIGHT { pool[i].y = 0 }
            else if pool[i].y < 0              { pool[i].y = SCREEN_HEIGHT - 2 }

            pool[i].lifeCount -= 1
        }
    }

    // MARK: - Draw

    /// Render all active shots into `buffer` as 3×3 dots.
    /// draw_dot() in Megaroids.c is an empty stub — the actual Mac Toolbox call is lost.
    /// A 3×3 logical dot is clearly visible at any integer scale factor.
    func drawAll(into buffer: inout [UInt16]) {
        for shot in pool where shot.isActive {
            drawDot(cx: shot.x, cy: shot.y, into: &buffer)
        }
    }

    // MARK: - Collision helpers

    /// Test shot at index `shotIdx` against asteroid bounding box.
    /// Returns true if (x, y) is within (ax, ay, aSize).
    func shotHits(shotIdx: Int, ax: Int, ay: Int, aSize: Int) -> Bool {
        guard pool[shotIdx].isActive else { return false }
        let sx = pool[shotIdx].x
        let sy = pool[shotIdx].y
        return sx >= ax && sx < ax + aSize &&
               sy >= ay && sy < ay + aSize
    }

    /// Kill shot at `index` (sets lifeCount to 0).
    mutating func kill(at index: Int) {
        pool[index].lifeCount = 0
    }

    // MARK: - Private

    /// Draw a 3×3 white dot centred at (cx, cy) into the buffer.
    /// Clears the relevant bits (bit 0 = white in our inverted-display convention).
    private func drawDot(cx: Int, cy: Int, into buffer: inout [UInt16]) {
        for dy in -1...1 {
            let row = cy + dy
            guard row >= 0, row < SCREEN_HEIGHT else { continue }
            let base = row * WORDS_PER_ROW
            for dx in -1...1 {
                let col = cx + dx
                guard col >= 0, col < SCREEN_WIDTH else { continue }
                let bitPos = 15 - (col % 16)
                buffer[base + col / 16] &= ~(UInt16(1) << bitPos)
            }
        }
    }
}

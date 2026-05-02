// Game/Explosion.swift
// Pool of up to NUMEXPLOSIONS simultaneous explosion animations.
//
// Source of truth: Megaroids.c start_explosion(), draw_explosions()
//
// Each explosion:
//   • Spawns with lifeCount = NUMFRAMES + 2 = 6
//   • Shares a global odd/even toggle; every odd tick: lifeCount--, figIndex += NUMDOTS
//   • Draws NUMDOTS (5) white dots per frame at dots[figIndex..figIndex+4] + (x, y)
//   • Last draw occurs when lifeCount == 2; slot freed when lifeCount reaches 0
//
// Slot allocation (Megaroids.c comment: "not enough time for more"):
//   Ship alive → search only slots 0..1
//   Ship dead  → search all NUMEXPLOSIONS (4) slots
//
// Dot rendering: 3×3 pixel block, matching Shot.swift, so dots are
// visible at any integer scale factor.

import Foundation

// MARK: - ExplosionRecord

struct ExplosionRecord {
    var x:        Int = 0
    var y:        Int = 0
    var lifeCount: Int = 0   // 0 = inactive; starts at NUMFRAMES + 2
    var figIndex:  Int = 0   // current offset into dots[]; steps by NUMDOTS each odd tick
}

// MARK: - ExplosionManager

struct ExplosionManager {

    var pool = [ExplosionRecord](repeating: ExplosionRecord(), count: NUMEXPLOSIONS)

    /// Mirrors Megaroids.c `static odd` in draw_explosions().
    /// Toggled once per tick in update(); odd ticks advance each explosion's frame.
    private var odd: Bool = false

    // MARK: - Reset

    mutating func reset() {
        for i in pool.indices { pool[i] = ExplosionRecord() }
        odd = false
    }

    // MARK: - Spawn

    /// Start an explosion centred at (x, y).
    ///
    /// - Parameters:
    ///   - x, y:     Centre pixel position (logical 512×342 coordinates).
    ///   - shipDead: Pass `true` when the ship is dead (hyper_count > 0); allows
    ///               all 4 slots to be used rather than the normal limit of 2.
    mutating func start(x: Int, y: Int, shipDead: Bool) {
        let limit = shipDead ? NUMEXPLOSIONS : 2
        for i in 0..<limit {
            if pool[i].lifeCount == 0 {
                pool[i] = ExplosionRecord(
                    x:        x,
                    y:        y,
                    lifeCount: NUMFRAMES + 2,
                    figIndex:  0
                )
                return
            }
        }
        // No free slot within the limit — silently drop (matches original behaviour).
    }

    // MARK: - Update (physics tick)

    /// Advance all active explosions by one tick.
    /// Call once per tick from GameEngine.updateGame(), before drawAll().
    mutating func update() {
        odd.toggle()
        if odd {
            for i in pool.indices where pool[i].lifeCount > 0 {
                pool[i].lifeCount -= 1
                pool[i].figIndex  += NUMDOTS
            }
        }
    }

    // MARK: - Draw

    /// Render all active explosions into `buffer` as 3×3 white dot clusters.
    /// Call once per tick from GameEngine.drawGame().
    func drawAll(into buffer: inout [UInt16]) {
        for record in pool where record.lifeCount > 1 {
            for d in 0..<NUMDOTS {
                let dot = dots[record.figIndex + d]
                drawDot(cx: record.x + dot.x, cy: record.y + dot.y, into: &buffer)
            }
        }
    }

    // MARK: - Private

    /// Draw a 3×3 white dot centred at (cx, cy).
    /// Clears bits to 0 = white in the inverted-display convention.
    /// Matches Shot.swift drawDot — visible at any integer scale factor.
    private func drawDot(cx: Int, cy: Int, into buffer: inout [UInt16]) {
        for dy in -1...1 {
            let row = cy + dy
            guard row >= 0, row < SCREEN_HEIGHT else { continue }
            let base = row * WORDS_PER_ROW
            for dx in -1...1 {
                let col = cx + dx
                guard col >= 0, col < SCREEN_WIDTH else { continue }
                let bitPos = 15 - (col & 15)
                buffer[base + (col >> 4)] &= ~(UInt16(1) << bitPos)
            }
        }
    }
}

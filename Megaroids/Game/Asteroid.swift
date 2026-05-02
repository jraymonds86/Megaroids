// Game/Asteroid.swift
// Asteroid pool, linked-list management, per-tick update/draw, collision helpers.
//
// Closely mirrors the original C: struct mrec, init_meteors(), add_meteor(),
// and draw_meteors() from Megaroids.c.
//
// Design:
//   • Pool of N=30 AsteroidRecord values; linked via Int indices (−1 = nil).
//   • Two index chains: firstIdx (active list head), freeIdx (free list head).
//   • update(into:) advances one tick: moves, wraps, manages life_count,
//     draws each active asteroid, and handles death + child spawning.
//   • Caller reads pendingScore and pendingExplosions after each tick.
//
// Sprite sizes:
//   Small  11 rows × 16 px  drawSprite16WithShadow
//   Medium 22 rows × 32 px  drawSprite32WithShadow
//   Large  41 rows × 48 px  drawSprite48WithShadow

import Foundation

// MARK: - AsteroidRecord

/// One entry in the asteroid pool. Mirrors `struct mrec` from Megaroids.c.
struct AsteroidRecord {
    var x:         Int = 0
    var y:         Int = 0
    var oldx:      Int = 0
    var oldy:      Int = 0
    var addx:      Int = 0
    var addy:      Int = 0
    var lifeCount: Int = 0
    var height:    Int = 0   // SMALLHEIGHT | MEDHEIGHT | BIGHEIGHT
    var next:      Int = -1  // index into pool; −1 = end-of-list
}

// MARK: - AsteroidManager

struct AsteroidManager {

    // MARK: Pool

    var pool = [AsteroidRecord](repeating: AsteroidRecord(), count: N)

    /// Head of the active asteroid linked list (−1 = empty).
    var firstIdx: Int = -1

    /// Head of the free-record linked list (−1 = pool exhausted).
    var freeIdx:  Int = -1

    // MARK: Static split state (mirrors `static int ax, ay` in add_meteor)

    /// Velocity offset computed by the first child spawn, reused (swapped) by the second.
    private var splitAx: Int = 0
    private var splitAy: Int = 0

    // MARK: Per-tick output (consumed by GameEngine each tick)

    /// Raw integer points accumulated this tick.  GameEngine applies these to score[].
    var pendingScore: Int = 0

    /// Explosion centre positions accumulated this tick.  GameEngine passes to Explosion.
    var pendingExplosions: [(x: Int, y: Int)] = []

    // MARK: Convenience

    /// True when no active asteroids remain (wave complete).
    var isEmpty: Bool { firstIdx == -1 }

    /// Number of active asteroid records (O(n) walk — debug / wave logic only).
    var activeCount: Int {
        var n = 0; var i = firstIdx
        while i != -1 { n += 1; i = pool[i].next }
        return n
    }

    // -------------------------------------------------------------------------
    // MARK: - Setup
    // -------------------------------------------------------------------------

    /// Link all N pool records into the free list.  Must be called before any
    /// other method.  Safe to call again to reset (e.g. at game-over).
    mutating func setup() {
        for i in 0..<N {
            pool[i] = AsteroidRecord()
            pool[i].next = i + 1 < N ? i + 1 : -1
        }
        freeIdx  = 0
        firstIdx = -1
        splitAx  = 0
        splitAy  = 0
        pendingScore = 0
        pendingExplosions.removeAll()
    }

    // -------------------------------------------------------------------------
    // MARK: - Wave initialisation  (mirrors init_meteors)
    // -------------------------------------------------------------------------

    /// Spawn `numBigs` large asteroids around the screen edges.
    ///
    /// Original C: `for (i = 0; i <= num_bigs; i++)` — iterates num_bigs+1 times.
    /// We use an exclusive range so the caller passes the desired asteroid count
    /// directly (e.g. START_BIGS for the first wave).
    mutating func initMeteors(numBigs: Int) {
        // Clear any leftover active asteroids first.
        resetActivelist()

        for _ in 0..<numBigs {
            guard freeIdx != -1 else {
                logger.log("AsteroidManager.initMeteors: pool exhausted", level: .warning)
                return
            }

            let idx = allocate()

            // Choose a random edge and random position along it.
            if random() & 8 != 0 {
                // Top or bottom edge
                pool[idx].x = random() & 511
                pool[idx].y = (random() & 4 != 0) ? SCREEN_HEIGHT - 1 : (1 - BIGHEIGHT)
            } else {
                // Left or right edge
                pool[idx].y = random() % SCREEN_HEIGHT
                pool[idx].x = (random() & 4 != 0) ? SCREEN_WIDTH - 1 : (1 - BIGHEIGHT)
            }

            // Velocity: ±1 on each axis (never zero on either axis).
            // Original C:
            //   addx = (random() & 1) - 1;  → 0 or -1
            //   addx += (addx >= 0);         → if −1: stays −1; if 0: becomes +1
            pool[idx].addx = velocitySign()
            pool[idx].addy = velocitySign()
            pool[idx].lifeCount = 5
            pool[idx].height    = BIGHEIGHT

            // Prepend to active list.
            pool[idx].next = firstIdx
            firstIdx = idx
        }

        logger.log("AsteroidManager: spawned \(numBigs) large asteroids", level: .debug)
    }

    // -------------------------------------------------------------------------
    // MARK: - Per-tick update (physics only)  (mirrors draw_meteors logic)
    // -------------------------------------------------------------------------

    /// Advance all active asteroids by one physics tick.
    /// Accumulates `pendingScore` and `pendingExplosions`; does NOT draw.
    /// Call once per tick from updateGame().  Follow with drawAll(into:).
    mutating func update() {
        pendingScore = 0
        pendingExplosions.removeAll()

        var prevIdx = -1
        var curIdx  = firstIdx

        while curIdx != -1 {
            pool[curIdx].oldx = pool[curIdx].x
            pool[curIdx].oldy = pool[curIdx].y

            pool[curIdx].lifeCount -= 1

            if pool[curIdx].lifeCount == 0 {
                // ── Asteroid is dead ─────────────────────────────────────────
                handleDeath(idx: curIdx)

                // Remove from active list; children were inserted after curIdx.
                let newNext = pool[curIdx].next
                if prevIdx == -1 {
                    firstIdx = newNext
                } else {
                    pool[prevIdx].next = newNext
                }
                free(idx: curIdx)

                // prevIdx unchanged; continue from newNext (first child if any).
                curIdx = newNext

            } else if pool[curIdx].lifeCount > 1 {
                // ── Alive and moving ─────────────────────────────────────────
                // Prevent life_count reaching 0 naturally (only a shot can kill).
                if pool[curIdx].lifeCount == 2 { pool[curIdx].lifeCount = 3 }

                pool[curIdx].x += pool[curIdx].addx
                pool[curIdx].y += pool[curIdx].addy
                wrapAsteroid(idx: curIdx)

                prevIdx = curIdx
                curIdx  = pool[curIdx].next

            } else {
                // lifeCount == 1: killed last tick; will die next tick.
                prevIdx = curIdx
                curIdx  = pool[curIdx].next
            }
        }
    }

    // -------------------------------------------------------------------------
    // MARK: - Draw  (call every frame, including while paused)
    // -------------------------------------------------------------------------

    /// Render all active asteroids (lifeCount > 1) into `buffer`.
    /// Safe to call without calling update() first — used for the paused frame.
    func drawAll(into buffer: inout [UInt16]) {
        var idx = firstIdx
        while idx != -1 {
            if pool[idx].lifeCount > 1 {
                draw(at: idx, into: &buffer)
            }
            idx = pool[idx].next
        }
    }

    // -------------------------------------------------------------------------
    // MARK: - Collision helpers
    // -------------------------------------------------------------------------

    /// Returns true if pixel (px, py) falls within any active asteroid's bounding box.
    /// Used for spawn safety check — does NOT kill the asteroid.
    /// Bounds: Megaroids.c hit() uses mptr->x + mptr->height >= x (inclusive upper bound).
    func containsPoint(x px: Int, y py: Int) -> Bool {
        var idx = firstIdx
        while idx != -1 {
            let r = pool[idx]
            if r.lifeCount > 1,
               px >= r.x, px <= r.x + r.height,
               py >= r.y, py <= r.y + r.height {
                return true
            }
            idx = r.next
        }
        return false
    }

    /// Test a point (px, py) against all active asteroids.
    /// Kills the first hit asteroid (sets lifeCount = 2) and returns its height,
    /// or nil if no hit.
    /// Used for BOTH shot hits and ship corner-point collision.
    /// Bounds: Megaroids.c hit() uses mptr->x + mptr->height >= x (inclusive upper bound).
    mutating func testShotHit(x px: Int, y py: Int) -> Int? {
        var idx = firstIdx
        while idx != -1 {
            let r = pool[idx]
            if r.lifeCount > 1,
               px >= r.x, px <= r.x + r.height,
               py >= r.y, py <= r.y + r.height {
                pool[idx].lifeCount = 2
                return r.height
            }
            idx = r.next
        }
        return nil
    }

    /// Returns true if any active asteroid's bounding box is within MIN_ROOM pixels
    /// of the given point.  Used by the respawn no_room() check.
    func isSpawnBlocked(x px: Int, y py: Int) -> Bool {
        var idx = firstIdx
        while idx != -1 {
            let r = pool[idx]
            if r.lifeCount > 1 {
                let dx = abs(r.x - px)
                let dy = abs(r.y - py)
                if dx < MIN_ROOM, dy < MIN_ROOM { return true }
            }
            idx = r.next
        }
        return false
    }

    // -------------------------------------------------------------------------
    // MARK: - Private helpers
    // -------------------------------------------------------------------------

    /// Handle a dying asteroid: score, explosion event, spawn children.
    private mutating func handleDeath(idx: Int) {
        let h = pool[idx].height

        if h != SMALLHEIGHT {
            if h == BIGHEIGHT {
                // Large asteroid dies → 20 pts, explosion centred at medium-half,
                // spawn 2 medium children.
                pendingExplosions.append((
                    x: pool[idx].x + MEDHEIGHT / 2,
                    y: pool[idx].y + MEDHEIGHT / 2
                ))
                pendingScore += 20
            } else {
                // Medium asteroid dies → 60 pts, explosion centred at big-half,
                // spawn 2 small children.
                pendingExplosions.append((
                    x: pool[idx].x + BIGHEIGHT / 2,
                    y: pool[idx].y + BIGHEIGHT / 2
                ))
                pendingScore += 60
            }
            // Spawn two children (second=false first, second=true second).
            addChild(from: idx, second: false)
            addChild(from: idx, second: true)
        } else {
            // Small asteroid dies → 200 pts, no children.
            pendingExplosions.append((
                x: pool[idx].x + SMALLHEIGHT / 2,
                y: pool[idx].y + SMALLHEIGHT / 2
            ))
            pendingScore += 200
        }
    }

    /// Spawn one child asteroid after `parentIdx` in the active list.
    /// Mirrors `add_meteor(mptr, second)` from Megaroids.c.
    ///
    /// `splitAx`/`splitAy` persist between the two calls per parent, so the
    /// second child's velocity offset is the swap of the first child's.
    private mutating func addChild(from parentIdx: Int, second: Bool) {
        guard freeIdx != -1 else {
            logger.log("AsteroidManager.addChild: pool exhausted", level: .warning)
            return
        }

        let childIdx = allocate()

        // Insert child immediately after parent in the active list.
        pool[childIdx].next  = pool[parentIdx].next
        pool[parentIdx].next = childIdx

        // Child is one size smaller than parent.
        pool[childIdx].height = pool[parentIdx].height == MEDHEIGHT ? SMALLHEIGHT : MEDHEIGHT

        // Velocity offset: fresh random for first child; swap for second child
        // (unless ax == ay, in which case fresh random again).
        // Original C: `static int ax, ay` — persists across the two add_meteor calls.
        if second && splitAx != splitAy {
            swap(&splitAx, &splitAy)
        } else {
            // Original C: `ax = ((random() & 32767) % 3) - 1` → gives −1, 0, or 1.
            splitAx = (random() % 3) - 1
            splitAy = (random() % 3) - 1
        }

        pool[childIdx].addx = pool[parentIdx].addx + splitAx
        if pool[childIdx].addx == 0 { pool[childIdx].addx = pool[parentIdx].addx }
        pool[childIdx].addy = pool[parentIdx].addy + splitAy
        if pool[childIdx].addy == 0 { pool[childIdx].addy = pool[parentIdx].addy }

        // Position offset from parent.
        // Original C: `addx << 1 + second` — in C, `+` binds tighter than `<<`,
        // so this is `addx << (1 + second)`.
        let xShift = second ? 2 : 1
        let yShift = second ? 1 : 2
        pool[childIdx].x = pool[parentIdx].x + pool[childIdx].height
                         + (pool[parentIdx].addx << xShift)
        pool[childIdx].y = pool[parentIdx].y + pool[childIdx].height
                         + (pool[parentIdx].addy << yShift)
        pool[childIdx].lifeCount = 5
    }

    /// Wrap a single asteroid's position at screen edges.
    ///
    /// Original C has two apparent transcription errors:
    ///   • x left-wrap assigns 341 (SCREEN_HEIGHT−1) instead of 511 (SCREEN_WIDTH−1).
    ///   • y bottom-wrap assigns `mptr->x = 341` instead of `mptr->y = 341`.
    /// Both are corrected here for correct gameplay.
    private mutating func wrapAsteroid(idx: Int) {
        let h = pool[idx].height
        if pool[idx].x >= SCREEN_WIDTH {
            pool[idx].x = 1 - h
        } else if pool[idx].x <= -h {
            pool[idx].x = SCREEN_WIDTH - 1
        }
        if pool[idx].y >= SCREEN_HEIGHT {
            pool[idx].y = 1 - h
        } else if pool[idx].y <= -h {
            pool[idx].y = SCREEN_HEIGHT - 1
        }
    }

    /// Draw one asteroid into the back buffer via SpriteRenderer.
    private func draw(at idx: Int, into buffer: inout [UInt16]) {
        let r = pool[idx]
        switch r.height {
        case SMALLHEIGHT:
            SpriteRenderer.drawSprite16WithShadow(
                into:       &buffer,
                sprite:     small_meteor,
                shadow:     small_shadowmask,
                startIndex: 0,
                rowCount:   SMALLHEIGHT,
                x: r.x, y: r.y
            )
        case MEDHEIGHT:
            SpriteRenderer.drawSprite32WithShadow(
                into:       &buffer,
                sprite:     medium_meteor,
                shadow:     medium_shadowmask,
                startIndex: 0,
                rowCount:   MEDHEIGHT,
                x: r.x, y: r.y
            )
        case BIGHEIGHT:
            SpriteRenderer.drawSprite48WithShadow(
                into:       &buffer,
                sprite:     big_meteor,
                shadow:     big_shadowmask,
                startIndex: 0,
                rowCount:   BIGHEIGHT,
                x: r.x, y: r.y
            )
        default:
            logger.log("AsteroidManager.draw: unknown height \(r.height)", level: .warning)
        }
    }

    // MARK: Pool allocation helpers

    /// Take the head of the free list and return its index.
    /// Precondition: freeIdx != -1.
    private mutating func allocate() -> Int {
        let idx = freeIdx
        freeIdx = pool[idx].next
        pool[idx] = AsteroidRecord()   // zero-initialise
        return idx
    }

    /// Return `idx` to the head of the free list.
    private mutating func free(idx: Int) {
        pool[idx].next = freeIdx
        freeIdx = idx
    }

    /// Move all active records back to the free list.
    private mutating func resetActivelist() {
        var idx = firstIdx
        while idx != -1 {
            let next = pool[idx].next
            pool[idx].next = freeIdx
            freeIdx = idx
            idx = next
        }
        firstIdx = -1
    }

    // MARK: Velocity helper

    /// Returns +1 or −1 with equal probability.
    /// Mirrors: `v = (random() & 1) - 1; v += (v >= 0);`
    ///   random()&1 == 0 → v = -1, (v>=0)=0 → -1
    ///   random()&1 == 1 → v =  0, (v>=0)=1 → +1
    private func velocitySign() -> Int {
        let r = random() & 1   // 0 or 1
        return r == 0 ? -1 : 1
    }
}

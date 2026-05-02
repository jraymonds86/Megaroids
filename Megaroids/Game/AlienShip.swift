// Game/AlienShip.swift
// Alien ship: spawn timing, movement, shooting, drawing, and collision.
//
// Source of truth: Megaroids.c draw_aship(), draw_little_ship(), hit(), shot_angle()
// and the main game-loop pseudocode comment at the top of that file.
//
// Two alien types:
//   Large (little_ship == false): ASHEIGHT=18 rows, ASWIDTH=30 px
//     Fires randomly (random angle 0–15 from shotaddx table).
//     Score when hit: 500 pts (add_to_score(5, 2)).
//   Small (little_ship == true): LASHEIGHT=10 rows, LASWIDTH=14 px
//     Fires aimed at player via shot_angle().
//     Score when hit: 1500 pts (add_to_score(5,2) + add_to_score(1,3)).
//
// Lifecycle:
//   aCount > 0  → alien not present; counts down from ALIEN_TIME each tick.
//   aCount == 0 → alien present; draw_aship / draw_little_ship runs every tick.
//   On exit (ashipx out of bounds) or death: aCount = ALIEN_TIME, start over.
//
// Animation: 3-frame cycle, one frame per tick.
// Vertical steering: changes direction every 32 px of horizontal travel;
//   forced to zero near screen edges (x < 64 or x > 448).
//
// Alien shot: occupies ShotManager.pool[NUMSHOTS] (index 5).
//   Large alien fires in a random direction.
//   Small alien aims at current player position.
//
// Collision notes (from Megaroids.c hit()):
//   Player shot vs alien  → testPlayerShotHit(x:y:)
//   Alien shot vs player  → testAlienShotHit(x:y:) (±10 px around ship centre)
//   Asteroid vs alien     → testAsteroidHit(ax:ay:aHeight:)

import Foundation

// MARK: - AlienShip

struct AlienShip {

    // MARK: Position / velocity

    var x:    Int = 0       // current pixel position
    var y:    Int = 0
    var oldX: Int = 0       // previous position (not used for rendering, kept for parity)
    var oldY: Int = 0
    var xv:   Int = 0       // horizontal velocity, px/tick (±2)
    private var yv: Int = 0 // vertical velocity, px/tick (0 or ±1)

    // MARK: State

    /// Countdown to next appearance. 0 = alien is currently on screen.
    var aCount:     Int  = ALIEN_TIME
    /// Set to true by a player shot or asteroid strike; processed at start of next tick.
    var isDead:     Bool = false
    /// false = large alien (draw_aship), true = small alien (draw_little_ship).
    var isLittle:   Bool = false

    // MARK: Animation

    /// 0, 1, or 2 — advances by 1 each tick (matches afig_def pointer advance in C).
    private var frameIndex: Int = 0

    // MARK: Sound trigger

    /// Set to true by fireShot() this tick; consumed by GameEngine for SHOT_SOUND.
    /// Reset to false at the start of each update() call.
    private(set) var firedThisTick: Bool = false

    // MARK: Spawn y cycling (Megaroids.c: aship_counter)

    /// Cycles through y-entry positions so successive aliens don't always enter at y=0.
    private var spawnCounter: Int = 0

    // MARK: - Reset

    mutating func reset() {
        x = 0; y = 0; oldX = 0; oldY = 0
        xv = 0; yv = 0
        aCount = ALIEN_TIME
        isDead = false; isLittle = false
        frameIndex = 0; spawnCounter = 0
        firedThisTick = false
    }

    // -------------------------------------------------------------------------
    // MARK: - Countdown / Spawn (called once per tick by GameEngine before draw)
    // -------------------------------------------------------------------------

    /// Decrement the between-appearance counter and spawn when it reaches zero.
    /// Call every tick regardless of alien presence.
    ///
    /// - Parameter waveK: current wave index; influences which alien type appears.
    mutating func tick(waveK: Int) {
        guard aCount > 0 else { return }
        aCount -= 1
        if aCount == 0 {
            spawnAlien(waveK: waveK)
        }
    }

    private mutating func spawnAlien(waveK: Int) {
        isDead = false
        frameIndex = 0
        yv = 0

        // Enter from a random horizontal edge.
        if random() & 1 != 0 {
            x  = -ASWIDTH    // enter from left, move right
            xv =  2
        } else {
            x  = 512         // enter from right, move left
            xv = -2
        }

        // Y entry position cycles via spawnCounter so the alien doesn't always
        // appear at the same height (Megaroids.c aship_counter "y location of alien").
        y = spawnCounter
        spawnCounter = (spawnCounter + 53) % (SCREEN_HEIGHT - ASHEIGHT)

        // Small alien first appears at wave 3+, random 50/50 thereafter.
        // DEBUG: lower threshold to wave 2 so littleSaucer can be tested without
        // waiting for wave 3.  Release builds retain the original wave-3 logic.
        #if DEBUG
        isLittle = (waveK >= 0) && Bool.random()
        #else
        isLittle = (waveK >= 3) && (random() & 1 != 0)
        #endif
    }

    // -------------------------------------------------------------------------
    // MARK: - Update  (call only when aCount == 0, i.e. alien is present)
    // -------------------------------------------------------------------------

    /// Move the alien, fire a shot, and advance the animation frame.
    ///
    /// - Parameters:
    ///   - shipX/Y: current integer ship pixel position (for small-alien aiming)
    ///   - shots:   the shared shot pool; pool[NUMSHOTS] is the alien shot slot
    ///
    /// Returns a pending explosion origin if the alien was killed or exited, or nil.
    mutating func update(
        shipX: Int, shipY: Int,
        shots: inout ShotManager
    ) -> (x: Int, y: Int, score: Int)? {

        firedThisTick = false   // reset each tick; set by fireShot() if alien fires

        // Consume the death flag set by a previous collision test.
        let dying = isDead
        isDead = false

        oldX = x; oldY = y

        // ── Vertical steering ────────────────────────────────────────────────
        // Megaroids.c: every 32 px of horizontal travel, randomly change yv.
        // Near screen edges (x < 64 or x > 448) force yv = 0.
        if x & 31 == 0 {
            let rnd = random() & 3
            if yv != 0 {
                if rnd & 1 != 0 { yv = 0 }
            } else {
                if      rnd == 0 { yv =  1 }
                else if rnd == 1 { yv = -1 }
            }
        }
        if x < 64 || x > (SCREEN_WIDTH - 64) { yv = 0 }

        y += yv
        x += xv

        // ── Vertical wrap ────────────────────────────────────────────────────
        let height = isLittle ? LASHEIGHT : ASHEIGHT
        if      y <= -height       { y = SCREEN_HEIGHT - 1 }
        else if y >= SCREEN_HEIGHT  { y = 1 - height }

        // ── Exit / death resolution ───────────────────────────────────────────
        // Megaroids.c: "if (aship_dead || ashipx >= 512 || ashipx <= -32)"
        //   → reset a_count = ALIEN_TIME (alien gone).
        // The original has a bug: the explosion `else if (aship_dead)` is dead
        // code. We fix it: trigger explosion on death, silent exit otherwise.
        if dying || x >= 512 || x <= -32 {
            aCount = ALIEN_TIME          // start the next appearance countdown
            shots.pool[NUMSHOTS] = ShotRecord()  // clear alien shot slot

            if dying {
                let cx = x + (isLittle ? LASWIDTH  : ASWIDTH)  / 2
                let cy = y + (isLittle ? LASHEIGHT : ASHEIGHT) / 2
                let pts = isLittle ? 1500 : 500
                logger.log("Alien killed at (\(cx),\(cy)); +\(pts)", level: .info)
                return (cx, cy, pts)
            }
            return nil
        }

        // ── Fire ──────────────────────────────────────────────────────────────
        // Megaroids.c: alien fires whenever pool[NUMSHOTS].life_count == 0.
        if shots.pool[NUMSHOTS].lifeCount == 0 {
            fireShot(shipX: shipX, shipY: shipY, shots: &shots)
        }

        // ── Advance animation frame ───────────────────────────────────────────
        frameIndex = (frameIndex + 1) % 3

        return nil
    }

    // -------------------------------------------------------------------------
    // MARK: - Draw
    // -------------------------------------------------------------------------

    /// Render the current animation frame of the alien into the back buffer.
    /// Call only when `aCount == 0`.
    func draw(into buffer: inout [UInt16]) {
        if isLittle {
            // small_alien_data: 3 frames × LASHEIGHT rows, pixel data in HIGH 16 bits
            let startIdx = frameIndex * LASHEIGHT
            SpriteRenderer.drawSmallAlien(
                into:       &buffer,
                data:       small_alien_data,
                startIndex: startIdx,
                rowCount:   LASHEIGHT,
                x: x, y: y
            )
        } else {
            // alien_data: 3 frames × ASHEIGHT rows, 32 px wide
            let startIdx = frameIndex * ASHEIGHT
            SpriteRenderer.drawAlien32(
                into:       &buffer,
                data:       alien_data,
                startIndex: startIdx,
                rowCount:   ASHEIGHT,
                x: x, y: y
            )
        }
    }

    // -------------------------------------------------------------------------
    // MARK: - Collision detection
    // -------------------------------------------------------------------------

    /// True if a player-shot pixel at (px, py) is inside the alien bounding box.
    /// Megaroids.c hit(): `!a_count && ashipx <= x && ashipx+width >= x && …`
    func testPlayerShotHit(px: Int, py: Int) -> Bool {
        guard aCount == 0 else { return false }
        let w = isLittle ? LASWIDTH  : ASWIDTH
        let h = isLittle ? LASHEIGHT : ASHEIGHT
        return px >= x && px <= x + w &&
               py >= y && py <= y + h
    }

    /// True if an alien-shot pixel (px, py) is within ±10 px of the ship's centre.
    /// Megaroids.c hit(): intshipx+(SCENTER-10)..intshipx+(SCENTER+10) etc.
    static func testAlienShotHit(px: Int, py: Int, shipX: Int, shipY: Int) -> Bool {
        let cx = shipX + SCENTER
        let cy = shipY + SCENTER
        return px >= cx - 10 && px <= cx + 10 &&
               py >= cy - 10 && py <= cy + 10
    }

    /// True if an asteroid bounding box (ax, ay, side aHeight) overlaps the alien.
    /// Megaroids.c draw_meteors(): checks signed differences vs width/height.
    func testAsteroidHit(ax: Int, ay: Int, aHeight: Int) -> Bool {
        guard aCount == 0 else { return false }
        let w = isLittle ? LASWIDTH  : ASWIDTH
        let h = isLittle ? LASHEIGHT : ASHEIGHT
        // Megaroids.c: mptr->x - ashipx < width && ashipx - mptr->x < mptr->height …
        return ax - x < w && x - ax < aHeight &&
               ay - y < h && y - ay < aHeight
    }

    // -------------------------------------------------------------------------
    // MARK: - Private helpers
    // -------------------------------------------------------------------------

    /// Compute the shot angle (0–15 rotation index) from (dx, dy) vector.
    ///
    /// Megaroids.c shot_angle():
    ///   Divides the plane into 8 octants and returns a rotation-table index.
    ///   x > 0 is "right", y > 0 is "down" (screen coordinates).
    private func shotAngle(dx: Int, dy: Int) -> Int {
        let ax = dx > 0 ? dx : -dx
        let ay = dy > 0 ? dy : -dy

        let angle: Int
        if      ay > ax << 2        { angle = 0 }
        else if ay >= ax << 1       { angle = 1 }
        else if ax > ay << 2        { angle = 4 }
        else if ax >= ay << 1       { angle = 3 }
        else                        { angle = 2 }

        if dx > 0 {
            return dy > 0 ? 8 - angle : angle
        } else {
            return dy > 0 ? 8 + angle : (16 - angle) & 15
        }
    }

    private mutating func fireShot(
        shipX: Int, shipY: Int,
        shots: inout ShotManager
    ) {
        let halfH = isLittle ? LASHEIGHT / 2 : ASHEIGHT / 2

        let rand: Int
        if isLittle {
            // Small alien: aim at player.
            rand = shotAngle(dx: shipX - x, dy: shipY - y)
        } else {
            // Large alien: random direction.
            rand = random() & 15
        }

        let vx = shotaddx[rand]
        let vy = shotaddx[(rand - 4) & 15]

        // Megaroids.c: sptr->x = (sptr->addx<<1) + ashipx + (ASHEIGHT/2)
        let sx = (vx << 1) + x + halfH
        let sy = (vy << 1) + y + halfH

        shots.pool[NUMSHOTS] = ShotRecord(
            x:         sx,
            y:         sy,
            oldx:      sx,
            oldy:      sy,
            addx:      vx,
            addy:      vy,
            lifeCount: SHOT_LIFE
        )
        firedThisTick = true
    }
}

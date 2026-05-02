// Game/GameConstants.swift
// All original #define constants from the Megaroids source, as Swift constants.

import Foundation

// MARK: - Display
let SCREEN_WIDTH   = 512
let SCREEN_HEIGHT  = 342

// MARK: - Player ship
let SHEIGHT        = 29     // ship bounding-box height used for screen-wrap math
let SCENTER        = 14     // ship bounding-box center offset
let SFRAME_ROWS    = 32     // total rows in ship sprite storage (always 64 UInt16 / 2)

// MARK: - Shots
let NUMSHOTS       = 5      // max simultaneous player shots (alien uses index 5)
let SHOT_LIFE      = 320/6  // shot lifetime in ticks (~53)

// MARK: - Explosions
let NUMDOTS        = 5      // dots per explosion frame
let NUMEXPLOSIONS  = 4      // max simultaneous explosions
let NUMFRAMES      = 4      // explosion animation frames

// MARK: - Asteroids
let SMALLHEIGHT    = 11
let MEDHEIGHT      = 22
let BIGHEIGHT      = 41
let N              = 30     // asteroid pool size
let START_BIGS     = 4
let MAX_BIGS       = 6

// MARK: - Alien ships
let ASHEIGHT       = 18     // large alien height in rows
let ASWIDTH        = 30     // large alien width in pixels
let LASHEIGHT      = 10     // small alien height in rows
let LASWIDTH       = 14     // small alien width in pixels
let ALIEN_TIME     = 20 * 60  // ticks between alien appearances (1200)
let FAST_BUMP      = 10 * 60  // heartbeat minimum interval (600)

// MARK: - Timing
let DONE_TIME                 = 90    // post-game pause (ticks, ~1.5 s)
let HYPER_TIME                = 60    // hyperspace transit (ticks)
let DEAD_TIME                 = 180   // respawn delay (ticks)
let START_TIME                = 120   // pre-round delay (ticks)
let HYPERSPACE_COOLDOWN_TICKS = 600   // 10 s post-jump lockout

// MARK: - Respawn
let MIN_ROOM       = 60     // clearance radius (px) for safe respawn

// MARK: - Game flow
let START_SHIPS    = 3
let SCORE_DIGITS   = 6

// MARK: - Spawn position
let CENTERX        = SCREEN_WIDTH  / 2 - 14   // ship spawn x pixel
let CENTERY        = SCREEN_HEIGHT / 2 - 14   // ship spawn y pixel

// MARK: - Physics lookup tables (from PDF inline game logic, not Megaroids.c)

/// Thrust vector per rotation step (x and y axes use the same table, y offset by 4)
let addx: [Int] = [0, 6, 11, 15, 16, 15, 11, 6, 0, -6, -11, -15, -16, -15, -11, -6]

/// Shot velocity contribution per rotation step
let shotaddx: [Int] = [0, 2, 3, 5, 5, 5, 3, 2, 0, -2, -3, -5, -5, -5, -3, -2]

// MARK: - Ship collision check offsets (from PDF; base offsets before + 15 centering)
// check1x[rot] is the x-offset of corner 1 from ship center (0-indexed = +15 applied here)
let check1x: [Int] = [0,2,5,8,9,8,5,2,0,-2,-5,-8,-9,-8,-5,-2].map { $0 + 15 }
let check2x: [Int] = [-3,-6,-5,-5,-3,-1,0,3,3,6,5,5,3,1,0,-3].map { $0 + 15 }
let check3x: [Int] = [3,3,0,-1,-3,-5,-5,-6,-3,-3,0,1,3,5,5,6].map { $0 + 15 }

// MARK: - Explosion dot positions
// Megaroids.c: struct dotrec dots[NUMDOTS*(NUMFRAMES+1)]
// 5 frames × 5 dots = 25 entries (frames 0–4, each 5 dots).
// figIndex starts at 0 and advances by NUMDOTS (5) each odd tick.
let dots: [(x: Int, y: Int)] = [
    (0,-5),  (5,0),  (3,4),   (-5,6),   (-6,-3),    // frame 0
    (0,-10), (10,0), (6,8),   (-10,12), (-12,-6),   // frame 1
    (0,-15), (15,0), (9,12),  (-15,18), (-18,-9),   // frame 2
    (0,-20), (20,0), (12,16), (-20,24), (-24,-12),  // frame 3
    (0,-25), (25,0), (15,20), (-25,30), (-30,-15),  // frame 4
]

// MARK: - Custom PRNG (from PDF; matches original Megaroids behaviour)
// Usage: call random() to get next value. Not thread-safe; game runs on main thread.
private var _seed: Int64 = 5_671_378_192

func tickcount() -> Int { Int(Date().timeIntervalSince1970 * 60) & 0x7FFF }

func random() -> Int {
    _seed = (_seed << 3) ^ (_seed >> 2) ^ Int64(tickcount())
    return Int(_seed & 0x7FFF)
}

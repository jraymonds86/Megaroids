// Data/SpriteFactory.swift
// Generates all 16 ship rotations from the 3 base definitions in SpriteData.swift.
//
// This is a direct Swift translation of the original expand_ships() from Megaroids.c.
// All three transforms operate in a 29×29 pixel space (rows/cols 0–28), matching the
// original C loops that iterate i,j from 0 to 28.  Pixels outside that region (rows/
// cols 29–31) remain 0xFFFF in the destination, preserving flame data in the base
// rotations and leaving expanded rotations cleanly white in those positions.
//
// Transform formulas (all in 0–28 coordinate space):
//   Step 2 — anti-diagonal:  dst[r][c] = src[28−c][28−r]   k=0,1   → rot[4−k]
//   Step 3 — y-flip:         dst[r][c] = src[28−r][c]       k=0..3  → rot[8−k]
//   Step 4 — x-flip:         dst[r][c] = src[r][28−c]       k=1..7  → rot[16−k]
//
// Call SpriteFactory.expandShips() once at app launch.
// After that, `ships`, `f1ships`, and `f2ships` contain all 16 rotations.

import Foundation

// MARK: - Expanded ship arrays  (module-level vars, populated by expandShips())

/// All 16 rotations — no flame.  Indices 0–2 = base data; 3–15 = computed.
var ships:   [[UInt16]] = ships_base   + Array(repeating: [UInt16](repeating: 0xFFFF, count: 64), count: 13)

/// All 16 rotations — small flame.
var f1ships: [[UInt16]] = f1ships_base + Array(repeating: [UInt16](repeating: 0xFFFF, count: 64), count: 13)

/// All 16 rotations — large flame.
var f2ships: [[UInt16]] = f2ships_base + Array(repeating: [UInt16](repeating: 0xFFFF, count: 64), count: 13)

// MARK: - SpriteFactory

enum SpriteFactory {

    /// Populate ships / f1ships / f2ships with all 16 rotations.
    /// Safe to call multiple times (idempotent).
    static func expandShips() {
        expand(&ships,   from: ships_base)
        expand(&f1ships, from: f1ships_base)
        expand(&f2ships, from: f2ships_base)
        logger.log("SpriteFactory: all 16 ship rotations expanded", level: .info)
    }

    // MARK: - Core expansion

    /// Pad a ship rotation array to exactly 64 UInt16 values (32 rows × 2 words).
    private static func pad64(_ data: [UInt16]) -> [UInt16] {
        guard data.count < 64 else { return data }
        return data + [UInt16](repeating: 0xFFFF, count: 64 - data.count)
    }

    private static func expand(_ target: inout [[UInt16]], from base: [[UInt16]]) {
        // Seed with the three hand-authored base rotations, padded to 64 values.
        target[0] = pad64(base[0])
        target[1] = pad64(base[1])
        target[2] = pad64(base[2])

        // Step 2 — anti-diagonal reflection, k=0,1 → rot[4-k]
        //   dst[r][c] = src[28-c][28-r]
        //   Original C: set_bit(i,j, get_bit(28-j, 28-i, ships[k]), ships[4-k])
        //   Geometric effect: rot[0]=up → rot[4]=right,  rot[1]=22.5° → rot[3]=67.5°
        for k in 0...1 {
            target[4 - k] = antiDiagReflect(target[k])
        }

        // Step 3 — vertical (y) flip, k=0…3 → rot[8-k]
        //   dst[r][c] = src[28-r][c]
        //   Original C: set_bit(i,j, get_bit(i, 28-j, ships[k]), ships[8-k])
        //   Geometric effect: rot[0]=up → rot[8]=down
        for k in 0...3 {
            target[8 - k] = yFlip(target[k])
        }

        // Step 4 — horizontal (x) flip, k=1…7 → rot[16-k]
        //   dst[r][c] = src[r][28-c]
        //   Original C: set_bit(i,j, get_bit(28-i, j, ships[k]), ships[16-k])
        //   Geometric effect: rot[4]=right → rot[12]=left
        for k in 1...7 {
            target[16 - k] = xFlip(target[k])
        }
    }

    // MARK: - Pixel helpers (29×29 active region within 32×32 storage)
    //
    // Storage: 64 UInt16s per rotation, 2 per row (MSB = col 0).
    // getPixel/setPixel address (row, col) within the 32×32 word-pair layout.

    private static func getPixel(_ data: [UInt16], row r: Int, col c: Int) -> UInt16 {
        let shift = UInt16(15 - (c % 16))
        return (data[r * 2 + c / 16] >> shift) & 1
    }

    private static func setPixel(_ data: inout [UInt16], row r: Int, col c: Int, value: UInt16) {
        let wi    = r * 2 + c / 16
        let shift = UInt16(15 - (c % 16))
        if value == 0 {
            data[wi] &= ~(UInt16(1) << shift)
        } else {
            data[wi] |=  (UInt16(1) << shift)
        }
    }

    // MARK: - Transforms  (29×29 space, axis = 28)

    /// Anti-diagonal reflection: dst[r][c] = src[28−c][28−r].
    private static func antiDiagReflect(_ src: [UInt16]) -> [UInt16] {
        var dst = [UInt16](repeating: 0xFFFF, count: 64)
        for r in 0..<29 {
            for c in 0..<29 {
                setPixel(&dst, row: r, col: c, value: getPixel(src, row: 28 - c, col: 28 - r))
            }
        }
        return dst
    }

    /// Vertical flip: dst[r][c] = src[28−r][c].
    private static func yFlip(_ src: [UInt16]) -> [UInt16] {
        var dst = [UInt16](repeating: 0xFFFF, count: 64)
        for r in 0..<29 {
            for c in 0..<29 {
                setPixel(&dst, row: r, col: c, value: getPixel(src, row: 28 - r, col: c))
            }
        }
        return dst
    }

    /// Horizontal flip: dst[r][c] = src[r][28−c].
    private static func xFlip(_ src: [UInt16]) -> [UInt16] {
        var dst = [UInt16](repeating: 0xFFFF, count: 64)
        for r in 0..<29 {
            for c in 0..<29 {
                setPixel(&dst, row: r, col: c, value: getPixel(src, row: r, col: 28 - c))
            }
        }
        return dst
    }
}

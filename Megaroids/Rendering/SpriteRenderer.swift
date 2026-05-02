// Rendering/SpriteRenderer.swift
// Draws 1-bit sprites into the GameRenderer back buffer using the original
// Mac AND-mask technique from the original Megaroids source.
//
// All coordinates are in logical 512×342 space.
//
// Two-pass masking (sprites with shadow mask):
//   backBuffer[row][word] |= shadowMaskRow   // fill interior white
//   backBuffer[row][word] &= spriteRow       // stamp black pixels
//
// Single-pass AND (player ship via draw_fig style — no shadow):
//   backBuffer[row][word] &= spriteRow
//
// Clip to screen bounds: rows/words outside 0..<342 / 0..<32 are silently skipped.

import Foundation

// MARK: - SpriteRenderer

struct SpriteRenderer {

    // MARK: 16-pixel-wide sprites (ships, small meteor, digits, HUD icon)

    /// Draw a 16-px-wide sprite from a [UInt16] array (two UInt16 per row = 32 px row).
    /// startRow: first index in data for this sprite, rowCount: number of rows to draw.
    /// Uses AND-only (no shadow) — suitable for the player ship.
    static func drawSprite16(
        into buffer: inout [UInt16],
        data: [UInt16],
        startIndex: Int,
        rowCount: Int,
        x: Int, y: Int
    ) {
        let wordX = x >> 4       // floor division — correct for negative x
        let bitShift = x & 15    // always 0..15 — correct for negative x
        for r in 0..<rowCount {
            let screenRow = y + r
            guard screenRow >= 0, screenRow < LOGICAL_HEIGHT else { continue }
            // Each row is 2 UInt16s combined to a UInt32
            let idx = startIndex + r * 2
            let combined = (UInt32(data[idx]) << 16) | UInt32(data[idx + 1])
            andRow32(into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: combined)
        }
    }

    /// Draw a 16-px-wide sprite+shadow. Both arrays indexed identically.
    static func drawSprite16WithShadow(
        into buffer: inout [UInt16],
        sprite: [UInt16], shadow: [UInt16],
        startIndex: Int,
        rowCount: Int,
        x: Int, y: Int
    ) {
        let wordX = x >> 4
        let bitShift = x & 15
        for r in 0..<rowCount {
            let screenRow = y + r
            guard screenRow >= 0, screenRow < LOGICAL_HEIGHT else { continue }
            let idx = startIndex + r * 2
            let spriteCombined = (UInt32(sprite[idx]) << 16) | UInt32(sprite[idx + 1])
            let shadowCombined = (UInt32(shadow[idx]) << 16) | UInt32(shadow[idx + 1])
            orRow32 (into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: shadowCombined)
            andRow32(into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: spriteCombined)
        }
    }

    // MARK: 32-pixel-wide sprites (medium meteor, alien shapes)

    /// Draw a 32-px-wide sprite (2 UInt16 per row, combined into UInt32).
    static func drawSprite32(
        into buffer: inout [UInt16],
        data: [UInt16],
        startIndex: Int,
        rowCount: Int,
        x: Int, y: Int
    ) {
        let wordX = x >> 4
        let bitShift = x & 15
        for r in 0..<rowCount {
            let screenRow = y + r
            guard screenRow >= 0, screenRow < LOGICAL_HEIGHT else { continue }
            let idx = startIndex + r * 2
            let combined = (UInt32(data[idx]) << 16) | UInt32(data[idx + 1])
            andRow32(into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: combined)
        }
    }

    static func drawSprite32WithShadow(
        into buffer: inout [UInt16],
        sprite: [UInt16], shadow: [UInt16],
        startIndex: Int,
        rowCount: Int,
        x: Int, y: Int
    ) {
        let wordX = x >> 4
        let bitShift = x & 15
        for r in 0..<rowCount {
            let screenRow = y + r
            guard screenRow >= 0, screenRow < LOGICAL_HEIGHT else { continue }
            let idx = startIndex + r * 2
            let spriteCombined = (UInt32(sprite[idx]) << 16) | UInt32(sprite[idx + 1])
            let shadowCombined = (UInt32(shadow[idx]) << 16) | UInt32(shadow[idx + 1])
            orRow32 (into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: shadowCombined)
            andRow32(into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: spriteCombined)
        }
    }

    // MARK: 48-pixel-wide sprites (big meteor — 3 UInt16 per row)

    static func drawSprite48WithShadow(
        into buffer: inout [UInt16],
        sprite: [UInt16], shadow: [UInt16],
        startIndex: Int,
        rowCount: Int,
        x: Int, y: Int
    ) {
        let wordX = x >> 4
        let bitShift = x & 15
        for r in 0..<rowCount {
            let screenRow = y + r
            guard screenRow >= 0, screenRow < LOGICAL_HEIGHT else { continue }
            let idx = startIndex + r * 3
            // Pack 3 × UInt16 into the HIGH 48 bits of UInt64 (bits 63..16).
            // andRow48/orRow48 expect the sprite occupying bits 63..16; bits 15..0 = 0.
            let sp64 = (UInt64(sprite[idx]) << 48) | (UInt64(sprite[idx+1]) << 32) | (UInt64(sprite[idx+2]) << 16)
            let sh64 = (UInt64(shadow[idx]) << 48) | (UInt64(shadow[idx+1]) << 32) | (UInt64(shadow[idx+2]) << 16)
            orRow48 (into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: sh64)
            andRow48(into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: sp64)
        }
    }

    // MARK: 32-pixel-wide alien sprites (stored as UInt32)

    static func drawAlien32(
        into buffer: inout [UInt16],
        data: [UInt32],
        startIndex: Int,
        rowCount: Int,
        x: Int, y: Int
    ) {
        let wordX = x >> 4
        let bitShift = x & 15
        for r in 0..<rowCount {
            let screenRow = y + r
            guard screenRow >= 0, screenRow < LOGICAL_HEIGHT else { continue }
            // alien_data uses positive encoding (1 = body pixel, 0 = background), but
            // the AND-mask renderer needs inverted encoding (0 = white body, 1 = transparent).
            // NOT the row before ANDing so the alien renders as white on the black field.
            andRow32(into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: ~data[startIndex + r])
        }
    }

    /// Small alien: 16 px stored in the HIGH 16 bits of each UInt32.
    static func drawSmallAlien(
        into buffer: inout [UInt16],
        data: [UInt32],
        startIndex: Int,
        rowCount: Int,
        x: Int, y: Int
    ) {
        let wordX = x >> 4
        let bitShift = x & 15
        for r in 0..<rowCount {
            let screenRow = y + r
            guard screenRow >= 0, screenRow < LOGICAL_HEIGHT else { continue }
            // small_alien_data uses positive encoding (1 = body pixel) in the HIGH 16 bits.
            // NOT the full UInt32 first so the 0-bits mark body pixels, then extract the
            // high 16 bits; the AND-mask renderer clears those to white. ✓
            let word = UInt16((~data[startIndex + r]) >> 16)
            andRow16(into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: word)
        }
    }

    // MARK: 8-pixel-wide (digits, HUD ship icon)

    /// Draw a single digit/icon row (8 px, stored in low 8 bits of UInt8).
    static func drawGlyph8(
        into buffer: inout [UInt16],
        data: [UInt8],
        startIndex: Int,
        rowCount: Int,
        x: Int, y: Int
    ) {
        let wordX = x >> 4
        let bitShift = x & 15
        for r in 0..<rowCount {
            let screenRow = y + r
            guard screenRow >= 0, screenRow < LOGICAL_HEIGHT else { continue }
            // Place 8 bits at top of a UInt16; low 8 bits = 0xFF (transparent) so
            // the andRow16 overflow into the next word is all-1s (no-op AND).
            let word = (UInt16(data[startIndex + r]) << 8) | 0x00FF
            andRow16(into: &buffer, row: screenRow, wordX: wordX, bitShift: bitShift, value: word)
        }
    }

    // MARK: - Private bit-blitting helpers

    /// AND a 16-bit value into the back buffer at (row, wordX) shifted by bitShift.
    /// bitShift == 0: value spans exactly one word.
    /// bitShift > 0: value spans two words.
    private static func andRow16(
        into buffer: inout [UInt16],
        row: Int, wordX: Int, bitShift: Int, value: UInt16
    ) {
        guard wordX >= 0, wordX < WORDS_PER_ROW else { return }
        let base = row * WORDS_PER_ROW
        if bitShift == 0 {
            buffer[base + wordX] &= value
        } else {
            // High part: sprite shifted right; top bitShift bits filled with 1s so
            // AND leaves buffer pixels above the sprite unchanged.
            // UInt16.max << (16 - bitShift) stays in UInt16 arithmetic — no overflow.
            let hi = (value >> bitShift) | (UInt16.max << (16 - bitShift))
            buffer[base + wordX] &= hi
            // Low part: sprite bits that overflow into the next word; bottom bits = 1s.
            if wordX + 1 < WORDS_PER_ROW {
                let lo = (value << (16 - bitShift)) | (UInt16.max >> bitShift)
                buffer[base + wordX + 1] &= lo
            }
        }
    }

    /// AND a 32-bit value into the back buffer at (row, wordX) with a bit shift.
    private static func andRow32(
        into buffer: inout [UInt16],
        row: Int, wordX: Int, bitShift: Int, value: UInt32
    ) {
        let base = row * WORDS_PER_ROW
        // Shift the 32-bit sprite into position within a 64-bit working value.
        // Bits BEFORE the sprite (leading) and AFTER it (trailing) must be 1s so
        // that ANDing them leaves buffer pixels outside the sprite unchanged.
        // Without this, the trailing zeros would clear buffer bits → white artefacts.
        let leadingOnes: UInt64 = bitShift > 0
            ? UInt64((1 << bitShift) - 1) << (64 - bitShift)
            : 0
        let trailingOnes: UInt64 = (UInt64(1) << (32 - bitShift)) - 1
        let expanded = leadingOnes | (UInt64(value) << (32 - bitShift)) | trailingOnes
        writeAnd48(into: &buffer, base: base, wordX: wordX, bits: expanded, spanWords: 3)
    }

    /// OR a 32-bit value into the back buffer.
    private static func orRow32(
        into buffer: inout [UInt16],
        row: Int, wordX: Int, bitShift: Int, value: UInt32
    ) {
        let base = row * WORDS_PER_ROW
        let expanded: UInt64 = UInt64(value) << (32 - bitShift)
        writeOr48(into: &buffer, base: base, wordX: wordX, bits: expanded, spanWords: 3)
    }

    /// AND a 48-bit value (high 48 bits of UInt64) into the buffer.
    private static func andRow48(
        into buffer: inout [UInt16],
        row: Int, wordX: Int, bitShift: Int, value: UInt64
    ) {
        let base = row * WORDS_PER_ROW
        // value: sprite occupies bits 63..16 (high 48 bits); bits 15..0 are 0.
        // Shift right by bitShift → sprite lands at bits (63-bitShift)..(16-bitShift).
        // A 48-bit sprite shifted by 0..15 always fits within 64 bits (bottom lands
        // at bit 1 in the worst case), so 4 words always suffice — no 5th word needed.
        //
        // Fill bits OUTSIDE the sprite with 1s so AND leaves those buffer pixels intact:
        //   leading ones : top bitShift bits (above the sprite)
        //   trailing ones: bottom (16 - bitShift) bits (below the sprite)
        let leadingOnes: UInt64 = bitShift > 0
            ? UInt64((1 << bitShift) - 1) << (64 - bitShift)
            : 0
        let trailingOnes: UInt64 = bitShift < 16
            ? (UInt64(1) << (16 - bitShift)) - 1
            : 0
        let expanded = leadingOnes | (value >> bitShift) | trailingOnes
        writeAnd48(into: &buffer, base: base, wordX: wordX, bits: expanded, spanWords: 4)
    }

    private static func orRow48(
        into buffer: inout [UInt16],
        row: Int, wordX: Int, bitShift: Int, value: UInt64
    ) {
        let base = row * WORDS_PER_ROW
        // value has sprite in bits 63..16. After shifting right by bitShift (0..15),
        // sprite occupies bits 63-bitShift..16-bitShift — always within 64 bits,
        // so 4 words always suffice; no 5th-word overflow is possible.
        let expanded: UInt64 = value >> bitShift
        writeOr48(into: &buffer, base: base, wordX: wordX, bits: expanded, spanWords: 4)
    }

    // MARK: Word-level helpers

    /// Apply AND using the top 16-bit lanes of `bits` into consecutive words starting at wordX.
    private static func writeAnd48(
        into buffer: inout [UInt16],
        base: Int, wordX: Int, bits: UInt64, spanWords: Int
    ) {
        for i in 0..<spanWords {
            let wx = wordX + i
            guard wx >= 0, wx < WORDS_PER_ROW else { continue }
            let shift = 64 - 16 * (i + 1)
            let mask: UInt16
            if shift >= 64 { mask = 0xFFFF }
            else { mask = UInt16(truncatingIfNeeded: bits >> shift) }
            buffer[base + wx] &= mask
        }
    }

    private static func writeOr48(
        into buffer: inout [UInt16],
        base: Int, wordX: Int, bits: UInt64, spanWords: Int
    ) {
        for i in 0..<spanWords {
            let wx = wordX + i
            guard wx >= 0, wx < WORDS_PER_ROW else { continue }
            let shift = 64 - 16 * (i + 1)
            let mask: UInt16
            if shift >= 64 { mask = 0 }
            else { mask = UInt16(truncatingIfNeeded: bits >> shift) }
            buffer[base + wx] |= mask
        }
    }
}

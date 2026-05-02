// Rendering/CRTRenderer.swift
// CRT aesthetic helpers for attract screens.
//
// Palette, scanline overlay, keycap shapes, and sprite-to-CGImage converters
// that render 1-bit sprite data in CRT green instead of the game's monochrome.
//
// All coordinates are in logical 512×342 space, identical to the game field.
// The integer scale factor applied by ContentView scales everything uniformly.

import SwiftUI
import CoreText
import CoreGraphics

// MARK: - CRT Palette

extension Color {
    /// Full-black attract background.
    static let crtBackground           = Color(red: 0x0A/255, green: 0x0A/255, blue: 0x0A/255)
    /// Primary phosphor green — text, sprites, borders.
    static let crtPrimary              = Color(red: 0x33/255, green: 0xFF/255, blue: 0x57/255)
    /// Dim green — dividers, secondary borders.
    static let crtDim                  = Color(red: 0x1A/255, green: 0x7A/255, blue: 0x2A/255)
    /// Wipe transition beam.
    static let crtWipeBeam             = Color.white
    /// HUD ship icon when hyperspace is unavailable (in-game only).
    static let crtHyperspaceUnavailable = Color(red: 0xFF/255, green: 0x33/255, blue: 0x33/255)
}

// MARK: - Raw CGColor constants for CGImage compositing
// (Used when a CGColor is needed rather than a SwiftUI Color.)

extension CGColor {
    static let crtGreen = CGColor(red: 0x33/255, green: 0xFF/255, blue: 0x57/255, alpha: 1)
}

// MARK: - CRTRenderer

struct CRTRenderer {

    // MARK: Scanline overlay

    /// Composite a 25%-opacity black strip over every other logical row.
    /// Call after all attract content is drawn, before the frame is presented.
    static func drawScanlines(in context: GraphicsContext, width: CGFloat, height: CGFloat) {
        let overlay = Color.black.opacity(0.25)
        var y: CGFloat = 1
        while y < height {
            context.fill(
                Path(CGRect(x: 0, y: y, width: width, height: 1)),
                with: .color(overlay)
            )
            y += 2
        }
    }

    // MARK: Keycap shapes

    /// Logical size of a keycap for the given label and font size.
    /// Single-character keys: fixed 16×14 px. Multi-character: text width + 6px × 14 px.
    static func keycapSize(for label: String, fontSize: CGFloat) -> CGSize {
        guard label.count > 1 else { return CGSize(width: 16, height: 14) }
        let charW = monoCharAdvance(fontSize: fontSize)
        return CGSize(width: (charW * CGFloat(label.count) + 6).rounded(), height: 14)
    }

    /// Draw a CRT-green keycap (dark fill, green 1px border, centered label) at `origin`.
    static func drawKeycap(
        in context: GraphicsContext,
        label: String,
        origin: CGPoint,
        fontSize: CGFloat
    ) {
        let size = keycapSize(for: label, fontSize: fontSize)
        let rect = CGRect(origin: origin, size: size)
        let path = Path(roundedRect: rect, cornerRadius: 2)

        context.fill(path, with: .color(.crtBackground))
        context.stroke(path, with: .color(.crtPrimary), lineWidth: 1)

        let center = CGPoint(x: rect.midX, y: rect.midY)
        context.draw(
            Text(label)
                .font(.custom("VCROSDMono", size: fontSize))
                .foregroundStyle(Color.crtPrimary),
            at: center,
            anchor: .center
        )
    }

    // MARK: Sprite → CRT green CGImage

    // Each function decodes 1-bit sprite data and returns a CGImage where:
    //   inked pixel (bit = 0) → CRT green, fully opaque
    //   background  (bit = 1) → transparent
    //
    // The returned CGImage is sized exactly to the sprite's logical pixel dimensions
    // and should be drawn with interpolation off (shouldInterpolate: false is set
    // on the image itself; call context.draw with .fill or a fixed rect at the call site).

    /// 16-px-wide sprite from a [UInt16] array (2 UInt16s per row; first word = pixels).
    static func greenImage16(
        data: [UInt16],
        startIndex: Int,
        rowCount: Int
    ) -> CGImage? {
        greenImageFromWords(pixelWidth: 16, rowCount: rowCount) { r in
            // High 16 bits of UInt64 = the 16 pixels (MSB = leftmost).
            UInt64(data[startIndex + r * 2]) << 48
        }
    }

    /// 32-px-wide sprite from a [UInt16] array (2 UInt16s per row → 32 pixels).
    static func greenImage32(
        data: [UInt16],
        startIndex: Int,
        rowCount: Int
    ) -> CGImage? {
        greenImageFromWords(pixelWidth: 32, rowCount: rowCount) { r in
            let idx = startIndex + r * 2
            return (UInt64(data[idx]) << 48) | (UInt64(data[idx + 1]) << 32)
        }
    }

    /// 48-px-wide sprite from a [UInt16] array (3 UInt16s per row → 48 pixels).
    static func greenImage48(
        data: [UInt16],
        startIndex: Int,
        rowCount: Int
    ) -> CGImage? {
        greenImageFromWords(pixelWidth: 48, rowCount: rowCount) { r in
            let idx = startIndex + r * 3
            return (UInt64(data[idx]) << 48) | (UInt64(data[idx + 1]) << 32) | (UInt64(data[idx + 2]) << 16)
        }
    }

    /// Large alien from a [UInt32] array (positive encoding: 1 = body pixel, 0 = background).
    static func greenImageAlien32(
        data: [UInt32],
        startIndex: Int,
        rowCount: Int
    ) -> CGImage? {
        greenImageFromWords(pixelWidth: 32, rowCount: rowCount) { r in
            // Invert: positive encoding → standard (0 = inked, 1 = background).
            UInt64(~data[startIndex + r]) << 32
        }
    }

    /// Small alien from a [UInt32] array (positive encoding, 16 px in the high 16 bits).
    static func greenImageSmallAlien(
        data: [UInt32],
        startIndex: Int,
        rowCount: Int
    ) -> CGImage? {
        greenImageFromWords(pixelWidth: 16, rowCount: rowCount) { r in
            let word = UInt16((~data[startIndex + r]) >> 16)
            return UInt64(word) << 48
        }
    }

    /// 8-px glyph (digits, HUD icon) from a [UInt8] array (low 8 bits per row).
    static func greenImageGlyph8(
        data: [UInt8],
        startIndex: Int,
        rowCount: Int
    ) -> CGImage? {
        greenImageFromWords(pixelWidth: 8, rowCount: rowCount) { r in
            UInt64(data[startIndex + r]) << 56
        }
    }

    /// 8-px glyph rendered in an arbitrary RGB color (used for the red HUD ship icon).
    static func coloredImageGlyph8(
        data: [UInt8],
        startIndex: Int,
        rowCount: Int,
        r: UInt8, g: UInt8, b: UInt8
    ) -> CGImage? {
        let pixelWidth = 8
        let bytesPerRow = pixelWidth * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * rowCount)
        for row in 0..<rowCount {
            let bits = UInt64(data[startIndex + row]) << 56
            let rowBase = row * bytesPerRow
            for bit in 0..<pixelWidth {
                let inked = (bits >> (63 - bit)) & 1 == 0
                if inked {
                    let px = rowBase + bit * 4
                    pixels[px]     = r
                    pixels[px + 1] = g
                    pixels[px + 2] = b
                    pixels[px + 3] = 0xFF
                }
            }
        }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(
            data: NSData(bytes: pixels, length: pixels.count)
        ) else { return nil }
        return CGImage(
            width: pixelWidth, height: rowCount,
            bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: bytesPerRow, space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil,
            shouldInterpolate: false, intent: .defaultIntent
        )
    }

    // MARK: - Private

    private static let _greenR: UInt8 = 0x33
    private static let _greenG: UInt8 = 0xFF
    private static let _greenB: UInt8 = 0x57

    /// Build an RGBA CGImage from per-row bit words.
    ///
    /// `rowBits` returns a UInt64 with the sprite's pixels packed into its HIGH
    /// `pixelWidth` bits (bit 63 = leftmost pixel). Bit value 0 = inked (CRT green);
    /// bit value 1 = background (transparent, RGBA = 0).
    private static func greenImageFromWords(
        pixelWidth: Int,
        rowCount: Int,
        rowBits: (Int) -> UInt64
    ) -> CGImage? {
        guard pixelWidth > 0, rowCount > 0 else { return nil }

        let bytesPerRow = pixelWidth * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * rowCount)

        for r in 0..<rowCount {
            let bits = rowBits(r)
            let rowBase = r * bytesPerRow
            for b in 0..<pixelWidth {
                let bitPos = 63 - b          // MSB = pixel 0 (leftmost)
                let inked = (bits >> bitPos) & 1 == 0
                if inked {
                    let px = rowBase + b * 4
                    pixels[px]     = _greenR
                    pixels[px + 1] = _greenG
                    pixels[px + 2] = _greenB
                    pixels[px + 3] = 0xFF
                }
                // transparent pixels: all bytes remain 0
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(
            data: NSData(bytes: pixels, length: pixels.count)
        ) else { return nil }

        return CGImage(
            width:             pixelWidth,
            height:            rowCount,
            bitsPerComponent:  8,
            bitsPerPixel:      32,
            bytesPerRow:       bytesPerRow,
            space:             colorSpace,
            bitmapInfo:        CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider:          provider,
            decode:            nil,
            shouldInterpolate: false,
            intent:            .defaultIntent
        )
    }

    /// Advance width of a single glyph in VCR OSD Mono at the given point size.
    /// VCR OSD Mono is monospace, so this equals the width of every character.
    private static func monoCharAdvance(fontSize: CGFloat) -> CGFloat {
        let font = CTFontCreateWithName("VCROSDMono" as CFString, fontSize, nil)
        var glyph = CGGlyph(0)
        var char  = UniChar(("M" as UnicodeScalar).value)
        CTFontGetGlyphsForCharacters(font, &char, &glyph, 1)
        var advance = CGSize.zero
        CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, &advance, 1)
        return advance.width
    }
}

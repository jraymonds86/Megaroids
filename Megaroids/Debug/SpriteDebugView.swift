// Debug/SpriteDebugView.swift
// Sprite debug overlay — activated by Cmd+D.
//
// Shows every sprite from SpriteData.swift at 3× scale.
// Two columns per sprite (where applicable):
//   Left  — raw sprite data only (0=black, 1=white)
//   Right — composited: shadow mask (gray tint where mask=1) overlaid with sprite
//
// This view must be validated before any game logic is written.
// If a sprite looks wrong, report the sprite name and bad row to Claude Code;
// Claude Code will fix Megaroids.c first, then update SpriteData.swift.

import SwiftUI

// MARK: - Pixel canvas

/// Renders a 2D pixel grid at a given scale.
/// pixels[row][col]: true = black, false = transparent/white
/// shadow[row][col]: true = fill white (used only in composited mode)
/// centerMark: if set, draws a magenta + crosshair at that (col, row) pixel —
///   used on ship sprites to show the logical rotation pivot (SCENTER, SCENTER).
private struct PixelCanvas: View {
    let pixels: [[Bool]]
    let shadow: [[Bool]]?   // nil → no shadow (raw mode or no mask exists)
    let scale: Int
    let background: Color   // color to show behind transparent pixels
    var centerMark: (col: Int, row: Int)? = nil

    var pixelWidth: Int { pixels.isEmpty ? 0 : pixels[0].count }
    var pixelHeight: Int { pixels.count }

    var body: some View {
        Canvas { context, _ in
            let s = CGFloat(scale)

            // ── Sprite pixels ──────────────────────────────────────────────
            for (row, rowPixels) in pixels.enumerated() {
                for (col, isBlack) in rowPixels.enumerated() {
                    let rect = CGRect(x: CGFloat(col) * s, y: CGFloat(row) * s,
                                      width: s, height: s)
                    let color: Color
                    if isBlack {
                        color = .black
                    } else if let shadow, shadow[row][col] {
                        color = .white     // shadow mask fill
                    } else {
                        color = background
                    }
                    context.fill(Path(rect), with: .color(color))
                }
            }

            // ── Center-point crosshair ─────────────────────────────────────
            // Drawn after pixels so it always shows on top.
            // A magenta + centered at (centerMark.col, centerMark.row):
            //   horizontal arm: cols (c-2)..(c+2), same row
            //   vertical arm  : rows (r-2)..(r+2), same col
            if let cm = centerMark {
                let c = CGFloat(cm.col)
                let r = CGFloat(cm.row)
                let armLen: CGFloat = 3   // half-length in sprite pixels

                // Horizontal bar
                let hRect = CGRect(
                    x: (c - armLen) * s, y: r * s,
                    width: (armLen * 2 + 1) * s, height: s
                )
                // Vertical bar
                let vRect = CGRect(
                    x: c * s, y: (r - armLen) * s,
                    width: s, height: (armLen * 2 + 1) * s
                )
                let crossColor = Color(red: 1.0, green: 0.0, blue: 1.0).opacity(0.75)
                context.fill(Path(hRect), with: .color(crossColor))
                context.fill(Path(vRect), with: .color(crossColor))
            }
        }
        .frame(
            width:  CGFloat(pixelWidth  * scale),
            height: CGFloat(pixelHeight * scale)
        )
    }
}

// MARK: - Single sprite box

/// One labelled sprite with optional side-by-side raw + composited columns.
private struct SpriteBox: View {
    let label: String
    let pixels: [[Bool]]
    let shadow: [[Bool]]?   // nil → only show raw column
    let scale: Int
    /// If set, a magenta crosshair is drawn at this (col, row) pivot pixel.
    var centerMark: (col: Int, row: Int)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(.secondary)

            HStack(spacing: 4) {
                // Raw column
                VStack(spacing: 0) {
                    PixelCanvas(pixels: pixels, shadow: nil,
                                scale: scale, background: .white,
                                centerMark: centerMark)
                        .border(Color.gray.opacity(0.4))
                    Text("raw")
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }

                // Composited column (only when a shadow mask exists)
                if let shadow {
                    VStack(spacing: 0) {
                        PixelCanvas(pixels: pixels, shadow: shadow,
                                    scale: scale,
                                    background: Color(white: 0.75),
                                    centerMark: centerMark)
                            .border(Color.gray.opacity(0.4))
                        Text("composited")
                            .font(.system(size: 8, design: .monospaced))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
        .padding(4)
        .background(Color(white: 0.96))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

// MARK: - Section helpers

/// Build the pixel grid for a 32px-wide sprite (ships / medium asteroid / large alien).
private func pixelGrid32(_ data: [UInt16], rows: Int) -> [[Bool]] {
    (0..<rows).map { spriteRow32(data, row: $0) }
}

/// Build the pixel grid for a 16px-wide sprite using the high word of each pair.
private func pixelGrid16(_ data: [UInt16], rows: Int) -> [[Bool]] {
    (0..<rows).map { spriteRow16(data, row: $0) }
}

/// Build the pixel grid for a 48px-wide sprite (large asteroid).
private func pixelGrid48(_ data: [UInt16], rows: Int) -> [[Bool]] {
    (0..<rows).map { spriteRow48(data, row: $0) }
}

/// Build the pixel grid for a 32px-wide UInt32 (long) alien sprite, one frame.
private func pixelGrid32Long(_ data: [UInt32], frame: Int, rows: Int) -> [[Bool]] {
    (0..<rows).map { spriteRow32Long(data, index: frame * rows + $0) }
}

/// Build the pixel grid for a 16px-wide UInt32 (long) small alien sprite, one frame.
private func pixelGrid16Long(_ data: [UInt32], frame: Int, rows: Int) -> [[Bool]] {
    (0..<rows).map { spriteRow16Long(data, index: frame * rows + $0) }
}

// MARK: - Main view

struct SpriteDebugView: View {
    private let scale = 3

    var body: some View {
        ScrollView([.vertical, .horizontal]) {
            VStack(alignment: .leading, spacing: 16) {

                // ── Ships: No Flame (all 16 rotations) ───────────────────────
                // Magenta crosshair marks the logical rotation pivot: (SCENTER, SCENTER).
                // For smooth rotation, the ship's visual center of mass should sit on
                // (or very close to) that crosshair in every frame.
                sectionHeader("Ships — No Flame  ✛ = rotation pivot (col \(SCENTER), row \(SCENTER))")
                ForEach([0, 8], id: \.self) { start in
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(start..<(start + 8), id: \.self) { rot in
                            SpriteBox(
                                label: "ships[\(rot)]",
                                pixels: pixelGrid32(ships[rot], rows: SFRAME_ROWS),
                                shadow: nil,
                                scale: scale,
                                centerMark: (col: SCENTER, row: SCENTER)
                            )
                        }
                    }
                }

                // ── Ships: Small Flame (all 16 rotations) ────────────────────
                sectionHeader("Ships — Small Flame  ✛ = rotation pivot")
                ForEach([0, 8], id: \.self) { start in
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(start..<(start + 8), id: \.self) { rot in
                            SpriteBox(
                                label: "f1ships[\(rot)]",
                                pixels: pixelGrid32(f1ships[rot], rows: SFRAME_ROWS),
                                shadow: nil,
                                scale: scale,
                                centerMark: (col: SCENTER, row: SCENTER)
                            )
                        }
                    }
                }

                // ── Ships: Large Flame (all 16 rotations) ────────────────────
                sectionHeader("Ships — Large Flame  ✛ = rotation pivot")
                ForEach([0, 8], id: \.self) { start in
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(start..<(start + 8), id: \.self) { rot in
                            SpriteBox(
                                label: "f2ships[\(rot)]",
                                pixels: pixelGrid32(f2ships[rot], rows: SFRAME_ROWS),
                                shadow: nil,
                                scale: scale,
                                centerMark: (col: SCENTER, row: SCENTER)
                            )
                        }
                    }
                }

                // ── Small Asteroid ────────────────────────────────────────────
                sectionHeader("Small Asteroid  (11 rows × 16 px)")
                HStack(alignment: .top, spacing: 8) {
                    SpriteBox(
                        label: "small_meteor",
                        pixels: pixelGrid16(small_meteor, rows: SMALLHEIGHT),
                        shadow: pixelGrid16(small_shadowmask, rows: SMALLHEIGHT),
                        scale: scale
                    )
                }

                // ── Medium Asteroid ───────────────────────────────────────────
                sectionHeader("Medium Asteroid  (22 rows × 32 px)")
                HStack(alignment: .top, spacing: 8) {
                    SpriteBox(
                        label: "medium_meteor",
                        pixels: pixelGrid32(medium_meteor, rows: MEDHEIGHT),
                        shadow: pixelGrid32(medium_shadowmask, rows: MEDHEIGHT),
                        scale: scale
                    )
                }

                // ── Large Asteroid ────────────────────────────────────────────
                sectionHeader("Large Asteroid  (41 rows × 48 px)")
                HStack(alignment: .top, spacing: 8) {
                    SpriteBox(
                        label: "big_meteor",
                        pixels: pixelGrid48(big_meteor, rows: BIGHEIGHT),
                        shadow: pixelGrid48(big_shadowmask, rows: BIGHEIGHT),
                        scale: scale
                    )
                }

                // ── Large Alien ───────────────────────────────────────────────
                sectionHeader("Large Alien  (18 rows × 32 px, 3 frames)")
                HStack(alignment: .top, spacing: 8) {
                    ForEach(0..<3, id: \.self) { frame in
                        SpriteBox(
                            label: "alien[frame \(frame)]",
                            pixels: pixelGrid32Long(alien_data, frame: frame, rows: ASHEIGHT),
                            shadow: nil,
                            scale: scale
                        )
                    }
                }

                // ── Small Alien ───────────────────────────────────────────────
                sectionHeader("Small Alien  (10 rows × 16 px, 3 frames)")
                HStack(alignment: .top, spacing: 8) {
                    ForEach(0..<3, id: \.self) { frame in
                        SpriteBox(
                            label: "small_alien[frame \(frame)]",
                            pixels: pixelGrid16Long(small_alien_data, frame: frame,
                                                    rows: LASHEIGHT),
                            shadow: nil,
                            scale: scale
                        )
                    }
                }

                // ── Digits 0–9 ────────────────────────────────────────────────
                sectionHeader("Digits 0–9  (9 rows × 8 px each)")
                HStack(alignment: .top, spacing: 8) {
                    ForEach(0..<10, id: \.self) { d in
                        SpriteBox(
                            label: "digits[\(d)]",
                            pixels: (0..<9).map { digitRow(digits, digit: d, row: $0) },
                            shadow: nil,
                            scale: scale
                        )
                    }
                }

                // ── HUD Ship Icon ─────────────────────────────────────────────
                sectionHeader("HUD Ship Icon  (10 rows × 8 px)")
                HStack(alignment: .top, spacing: 8) {
                    SpriteBox(
                        label: "small_ship",
                        pixels: (0..<10).map { row in
                            (0..<8).map { col in ((small_ship[row] >> (7 - col)) & 1) == 0 }
                        },
                        shadow: nil,
                        scale: scale
                    )
                }

                Spacer(minLength: 20)
            }
            .padding()
        }
        .background(Color(white: 0.9))
        .navigationTitle("Sprite Debug Viewer")
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(.primary)
    }
}

#Preview {
    SpriteDebugView()
        .frame(width: 900, height: 700)
}

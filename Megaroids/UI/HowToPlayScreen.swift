// UI/HowToPlayScreen.swift
// Attract-cycle how-to-play screen (512×342 logical pixels).
// Keycap shapes, sprite scoring icons, and key reference layout.
// Purely presentational; caller drives tick.

import SwiftUI

struct HowToPlayScreen: View {

    let tick: Int

    @State private var sprites = HowToPlaySpriteImages()

    private let W = CGFloat(LOGICAL_WIDTH)
    private let H = CGFloat(LOGICAL_HEIGHT)

    // Font size used for all body text and keycap labels.
    private let bodySize: CGFloat  = 10
    // Left margin for the keycap / label rows.
    private let leftX:   CGFloat   = 40
    // X position where the action label starts (right of widest keycap group).
    private let actionX: CGFloat   = 170

    var body: some View {
        Canvas { ctx, _ in
            ctx.fill(Path(CGRect(x: 0, y: 0, width: W, height: H)),
                     with: .color(.crtBackground))

            drawTitle(ctx)
            drawControls(ctx)
            drawDivider(ctx)
            drawScoring(ctx)
            drawNewShipLine(ctx)

            CRTRenderer.drawScanlines(in: ctx, width: W, height: H)
        }
        .frame(width: W, height: H)
    }

    // -------------------------------------------------------------------------
    // MARK: - Draw sections
    // -------------------------------------------------------------------------

    private func drawTitle(_ ctx: GraphicsContext) {
        ctx.draw(crtText("═ HOW TO PLAY ═", size: 16),
                 at: CGPoint(x: W / 2, y: 30), anchor: .center)
    }

    // Controls table: keycap(s) on left, action label on right.
    private func drawControls(_ ctx: GraphicsContext) {
        let rowHeight: CGFloat = 22
        let startY:    CGFloat = 60

        let rows: [(keys: [String], action: String)] = [
            (["Z", "X"],    "Rotate Left / Right"),
            (["/"],         "Thrust"),
            (["SHIFT"],     "Fire"),
            (["SPACE"],     "Hyperspace  (15 sec cooldown)"),
            (["P"],         "Pause"),
        ]

        for (i, row) in rows.enumerated() {
            let cy = startY + CGFloat(i) * rowHeight
            var cursorX = leftX

            for (ki, label) in row.keys.enumerated() {
                let kSize = CRTRenderer.keycapSize(for: label, fontSize: bodySize)
                // Top of keycap vertically centered on row midpoint
                let kTop = cy - kSize.height / 2
                CRTRenderer.drawKeycap(in: ctx, label: label,
                                       origin: CGPoint(x: cursorX, y: kTop),
                                       fontSize: bodySize)
                cursorX += kSize.width
                // Small gap between adjacent keycaps in same row
                if ki < row.keys.count - 1 { cursorX += 5 }
            }

            ctx.draw(crtText(row.action, size: bodySize),
                     at: CGPoint(x: actionX, y: cy), anchor: .leading)
        }
    }

    private func drawDivider(_ ctx: GraphicsContext) {
        let y: CGFloat = 180
        ctx.stroke(
            Path { p in p.move(to: CGPoint(x: leftX, y: y))
                         p.addLine(to: CGPoint(x: W - leftX, y: y)) },
            with: .color(.crtDim),
            lineWidth: 1
        )
    }

    // Scoring rows — same horizontal layout as TitleScreen.
    // Meteor group (214 px) and alien pair (141 px) are each centered at x = 256.
    private func drawScoring(_ ctx: GraphicsContext) {
        let meteorCY: CGFloat = 218   // below divider at y=180
        let alienCY:  CGFloat = 268

        // Meteor row: three items spread horizontally, all center-aligned vertically.
        drawScoringItem(ctx, image: sprites.smallMeteor,
                        iconW: 16, iconH: CGFloat(SMALLHEIGHT), label: "=20",
                        x: 149, cy: meteorCY)
        drawScoringItem(ctx, image: sprites.medMeteor,
                        iconW: 32, iconH: CGFloat(MEDHEIGHT),   label: "=60",
                        x: 209, cy: meteorCY)
        drawScoringItem(ctx, image: sprites.bigMeteor,
                        iconW: 48, iconH: CGFloat(BIGHEIGHT),   label: "=200",
                        x: 285, cy: meteorCY)

        // Alien row: two items centered horizontally.
        drawScoringItem(ctx, image: sprites.lgAlien,
                        iconW: CGFloat(ASWIDTH),  iconH: CGFloat(ASHEIGHT),  label: "=500",
                        x: 186, cy: alienCY)
        drawScoringItem(ctx, image: sprites.smAlien,
                        iconW: CGFloat(LASWIDTH), iconH: CGFloat(LASHEIGHT), label: "=1500",
                        x: 276, cy: alienCY)
    }

    private func drawScoringItem(
        _ ctx: GraphicsContext,
        image: CGImage?,
        iconW: CGFloat,
        iconH: CGFloat,
        label: String,
        x: CGFloat,
        cy: CGFloat
    ) {
        if let img = image {
            ctx.draw(Image(img, scale: 1, label: Text("")),
                     in: CGRect(x: x, y: cy - iconH / 2, width: iconW, height: iconH))
        }
        ctx.draw(crtText(label, size: bodySize),
                 at: CGPoint(x: x + iconW + 4, y: cy), anchor: .leading)
    }

    private func drawNewShipLine(_ ctx: GraphicsContext) {
        ctx.draw(crtText("New ship every 10,000 points", size: bodySize),
                 at: CGPoint(x: W / 2, y: 308), anchor: .center)
    }

    // -------------------------------------------------------------------------
    // MARK: - Helpers
    // -------------------------------------------------------------------------

    private func crtText(_ s: String, size: CGFloat) -> Text {
        Text(s)
            .font(.custom("VCROSDMono", size: size))
            .foregroundStyle(Color.crtPrimary)
    }
}

// MARK: - Pre-built sprite images

private struct HowToPlaySpriteImages {
    let smallMeteor: CGImage? = CRTRenderer.greenImage16(
        data: small_meteor, startIndex: 0, rowCount: SMALLHEIGHT)
    let medMeteor:   CGImage? = CRTRenderer.greenImage32(
        data: medium_meteor, startIndex: 0, rowCount: MEDHEIGHT)
    let bigMeteor:   CGImage? = CRTRenderer.greenImage48(
        data: big_meteor, startIndex: 0, rowCount: BIGHEIGHT)
    let lgAlien:     CGImage? = CRTRenderer.greenImageAlien32(
        data: alien_data, startIndex: 0, rowCount: ASHEIGHT)
    let smAlien:     CGImage? = CRTRenderer.greenImageSmallAlien(
        data: small_alien_data, startIndex: 0, rowCount: LASHEIGHT)
}

// MARK: - Preview

#Preview {
    HowToPlayScreen(tick: 0)
}

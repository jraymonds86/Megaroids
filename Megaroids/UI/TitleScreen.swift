// UI/TitleScreen.swift
// Attract-cycle title screen rendered into the 512×342 logical canvas.
// Full Canvas draw; caller supplies `tick` for blink timing.
// Purely presentational — no key handling; parent drives tick and game start.

import SwiftUI

// MARK: - TitleScreen

struct TitleScreen: View {

    let store: HighScoreStore
    /// Tick count since this screen became active (60 Hz, starts at 0).
    let tick: Int

    @State private var sprites = TitleSpriteImages()

    // "PRESS ANY KEY TO START" is visible during even 30-tick intervals.
    private var blinkOn: Bool { (tick / 30) % 2 == 0 }

    private let W = CGFloat(LOGICAL_WIDTH)
    private let H = CGFloat(LOGICAL_HEIGHT)

    var body: some View {
        Canvas { ctx, _ in
            // 1. Dark field
            ctx.fill(Path(CGRect(x: 0, y: 0, width: W, height: H)),
                     with: .color(.crtBackground))

            // 2. Content layers
            drawTitleBox(ctx)
            drawNewShipLine(ctx)
            drawScoringRow1(ctx)
            drawScoringRow2(ctx)
            if blinkOn { drawPrompt(ctx) }
            drawTopScore(ctx)

            // 3. Scanline overlay — always on top
            CRTRenderer.drawScanlines(in: ctx, width: W, height: H)
        }
        .frame(width: W, height: H)
    }

    // -------------------------------------------------------------------------
    // MARK: - Draw sections
    // -------------------------------------------------------------------------

    private func drawTitleBox(_ ctx: GraphicsContext) {
        let box = CGRect(x: 20, y: 36, width: 472, height: 82)
        let path = Path(roundedRect: box, cornerRadius: 4)
        ctx.fill(path, with: .color(.crtBackground))
        ctx.stroke(path, with: .color(.crtPrimary), lineWidth: 1)

        let cx = W / 2
        ctx.draw(text("MEGAROIDS", size: 22),
                 at: CGPoint(x: cx, y: 63), anchor: .center)
        ctx.draw(text("Originally by", size: 11),
                 at: CGPoint(x: cx, y: 84), anchor: .center)
        ctx.draw(text("Mike and Mitch Bunnell", size: 11),
                 at: CGPoint(x: cx, y: 100), anchor: .center)
    }

    private func drawNewShipLine(_ ctx: GraphicsContext) {
        ctx.draw(text("New ship every 10,000 points", size: 11),
                 at: CGPoint(x: W / 2, y: 134), anchor: .center)
    }

    // Meteor icons + point values — three items spread horizontally, all center-aligned.
    // Group width = 214 px, centered at x = 256.
    private func drawScoringRow1(_ ctx: GraphicsContext) {
        let cy: CGFloat = 174   // vertical center of all three icons and labels
        let smX:  CGFloat = 149
        let medX: CGFloat = 209
        let bigX: CGFloat = 285

        if let img = sprites.smallMeteor {
            let h = CGFloat(SMALLHEIGHT)
            ctx.draw(Image(img, scale: 1, label: Text("")),
                     in: CGRect(x: smX, y: cy - h / 2, width: 16, height: h))
        }
        ctx.draw(text("=20", size: 11), at: CGPoint(x: smX + 20, y: cy), anchor: .leading)

        if let img = sprites.medMeteor {
            let h = CGFloat(MEDHEIGHT)
            ctx.draw(Image(img, scale: 1, label: Text("")),
                     in: CGRect(x: medX, y: cy - h / 2, width: 32, height: h))
        }
        ctx.draw(text("=60", size: 11), at: CGPoint(x: medX + 36, y: cy), anchor: .leading)

        if let img = sprites.bigMeteor {
            let h = CGFloat(BIGHEIGHT)
            ctx.draw(Image(img, scale: 1, label: Text("")),
                     in: CGRect(x: bigX, y: cy - h / 2, width: 48, height: h))
        }
        ctx.draw(text("=200", size: 11), at: CGPoint(x: bigX + 52, y: cy), anchor: .leading)
    }

    // Alien icons + point values — two items centered horizontally.
    // Group width = 141 px, centered at x ≈ 256.
    private func drawScoringRow2(_ ctx: GraphicsContext) {
        let cy: CGFloat = 218   // vertical center of both icons and labels
        let lgX: CGFloat = 186
        let smX: CGFloat = 276

        if let img = sprites.lgAlien {
            let h = CGFloat(ASHEIGHT)
            ctx.draw(Image(img, scale: 1, label: Text("")),
                     in: CGRect(x: lgX, y: cy - h / 2, width: CGFloat(ASWIDTH), height: h))
        }
        ctx.draw(text("=500", size: 11), at: CGPoint(x: lgX + 34, y: cy), anchor: .leading)

        if let img = sprites.smAlien {
            let h = CGFloat(LASHEIGHT)
            ctx.draw(Image(img, scale: 1, label: Text("")),
                     in: CGRect(x: smX, y: cy - h / 2, width: CGFloat(LASWIDTH), height: h))
        }
        ctx.draw(text("=1500", size: 11), at: CGPoint(x: smX + 18, y: cy), anchor: .leading)
    }

    private func drawPrompt(_ ctx: GraphicsContext) {
        ctx.draw(text("══ PRESS ANY KEY TO START ══", size: 11),
                 at: CGPoint(x: W / 2, y: 257), anchor: .center)
    }

    private func drawTopScore(_ ctx: GraphicsContext) {
        guard let top = store.highScores.first else { return }
        let line = String(format: "TOP  WAVE %-2d  SCORE %06d", top.wave, top.score)
        ctx.draw(text(line, size: 10),
                 at: CGPoint(x: W / 2, y: 288), anchor: .center)
    }

    // -------------------------------------------------------------------------
    // MARK: - Helpers
    // -------------------------------------------------------------------------

    private func text(_ s: String, size: CGFloat) -> Text {
        Text(s)
            .font(.custom("VCROSDMono", size: size))
            .foregroundStyle(Color.crtPrimary)
    }
}

// MARK: - Pre-built sprite images

/// CGImages for each scoring icon, built once and reused every frame.
private struct TitleSpriteImages {
    let smallMeteor: CGImage? = CRTRenderer.greenImage16(
        data: small_meteor, startIndex: 0, rowCount: SMALLHEIGHT)

    let medMeteor: CGImage? = CRTRenderer.greenImage32(
        data: medium_meteor, startIndex: 0, rowCount: MEDHEIGHT)

    let bigMeteor: CGImage? = CRTRenderer.greenImage48(
        data: big_meteor, startIndex: 0, rowCount: BIGHEIGHT)

    let lgAlien: CGImage? = CRTRenderer.greenImageAlien32(
        data: alien_data, startIndex: 0, rowCount: ASHEIGHT)

    let smAlien: CGImage? = CRTRenderer.greenImageSmallAlien(
        data: small_alien_data, startIndex: 0, rowCount: LASHEIGHT)
}

// MARK: - Preview

#Preview {
    @Previewable @State var tick = 0
    let store = HighScoreStore()

    return TitleScreen(store: store, tick: tick)
        .onAppear {
            Timer.scheduledTimer(withTimeInterval: 1.0/60.0, repeats: true) { _ in
                tick += 1
            }
        }
}

// UI/HighScoreTableScreen.swift
// Attract-cycle high score table (512×342 logical pixels).
// Wave-first ranked table with optional inverted highlight row.
// Purely presentational; caller drives tick and clears recent highlight.

import SwiftUI

struct HighScoreTableScreen: View {

    let store: HighScoreStore
    /// Tick count since this screen became active (60 Hz, starts at 0).
    let tick: Int

    private let W = CGFloat(LOGICAL_WIDTH)
    private let H = CGFloat(LOGICAL_HEIGHT)

    // Column horizontal centers / anchors
    private let xRank:     CGFloat = 70
    private let xInitials: CGFloat = 185
    private let xWave:     CGFloat = 295
    private let xScore:    CGFloat = 440   // right-aligned to this edge

    // Vertical layout
    private let yTitle:   CGFloat = 34
    private let yHeader:  CGFloat = 62
    private let yDivider: CGFloat = 74
    private let yRow0:    CGFloat = 90
    private let rowStep:  CGFloat = 28

    var body: some View {
        Canvas { ctx, _ in
            ctx.fill(Path(CGRect(x: 0, y: 0, width: W, height: H)),
                     with: .color(.crtBackground))

            drawTitle(ctx)
            drawHeaderAndDivider(ctx)
            drawRows(ctx)

            CRTRenderer.drawScanlines(in: ctx, width: W, height: H)
        }
        .frame(width: W, height: H)
    }

    // -------------------------------------------------------------------------
    // MARK: - Draw sections
    // -------------------------------------------------------------------------

    private func drawTitle(_ ctx: GraphicsContext) {
        ctx.draw(crtText("═ HIGH SCORES ═", size: 16),
                 at: CGPoint(x: W / 2, y: yTitle), anchor: .center)
    }

    private func drawHeaderAndDivider(_ ctx: GraphicsContext) {
        ctx.draw(crtText("RANK", size: 10),
                 at: CGPoint(x: xRank, y: yHeader), anchor: .center)
        ctx.draw(crtText("INITIALS", size: 10),
                 at: CGPoint(x: xInitials, y: yHeader), anchor: .center)
        ctx.draw(crtText("WAVE", size: 10),
                 at: CGPoint(x: xWave, y: yHeader), anchor: .center)
        ctx.draw(crtText("SCORE", size: 10),
                 at: CGPoint(x: xScore, y: yHeader), anchor: .trailing)

        // Horizontal divider in dim green
        ctx.stroke(
            Path { p in p.move(to: CGPoint(x: 30, y: yDivider))
                         p.addLine(to: CGPoint(x: W - 30, y: yDivider)) },
            with: .color(.crtDim),
            lineWidth: 1
        )
    }

    private func drawRows(_ ctx: GraphicsContext) {
        let recent = store.recentlyInsertedIndex

        for (i, entry) in store.highScores.enumerated() {
            let cy = yRow0 + CGFloat(i) * rowStep
            let highlighted = (i == recent)

            if highlighted {
                // Inverted row: green background, dark text
                let rowRect = CGRect(x: 30, y: cy - 9, width: W - 60, height: 18)
                ctx.fill(Path(rowRect), with: .color(.crtPrimary))
                drawRowContent(ctx, rank: i + 1, entry: entry,
                               cy: cy, fg: Color.crtBackground)
            } else {
                drawRowContent(ctx, rank: i + 1, entry: entry,
                               cy: cy, fg: Color.crtPrimary)
            }
        }
    }

    private func drawRowContent(
        _ ctx: GraphicsContext,
        rank: Int,
        entry: HighScoreEntry,
        cy: CGFloat,
        fg: Color
    ) {
        ctx.draw(styledText("\(rank)", size: 11, fg: fg),
                 at: CGPoint(x: xRank, y: cy), anchor: .center)
        ctx.draw(styledText(entry.initials, size: 11, fg: fg),
                 at: CGPoint(x: xInitials, y: cy), anchor: .center)
        ctx.draw(styledText("\(entry.wave)", size: 11, fg: fg),
                 at: CGPoint(x: xWave, y: cy), anchor: .center)
        ctx.draw(styledText(String(format: "%06d", entry.score), size: 11, fg: fg),
                 at: CGPoint(x: xScore, y: cy), anchor: .trailing)
    }

    // -------------------------------------------------------------------------
    // MARK: - Helpers
    // -------------------------------------------------------------------------

    private func crtText(_ s: String, size: CGFloat) -> Text {
        styledText(s, size: size, fg: .crtPrimary)
    }

    private func styledText(_ s: String, size: CGFloat, fg: Color) -> Text {
        Text(s)
            .font(.custom("VCROSDMono", size: size))
            .foregroundStyle(fg)
    }
}

// MARK: - Preview

#Preview {
    let store = HighScoreStore()
    return HighScoreTableScreen(store: store, tick: 0)
}

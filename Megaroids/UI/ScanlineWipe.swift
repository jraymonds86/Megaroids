// UI/ScanlineWipe.swift
// Top-to-bottom scanline wipe transition between two 512×342 attract screens.
// Outgoing screen is frozen below the wipe line; incoming screen is revealed above.
// Generic over the two screen views to avoid AnyView type erasure overhead.

import SwiftUI

struct ScanlineWipe<Outgoing: View, Incoming: View>: View {

    /// Current wipe line position in logical pixels (0 = just started, 342 = done).
    let wipeY: CGFloat

    /// The screen being replaced — rendered frozen at `wipeY` and below.
    @ViewBuilder let outgoing: () -> Outgoing
    /// The screen being revealed — rendered at `0` and above the wipe line.
    @ViewBuilder let incoming: () -> Incoming

    private let W = CGFloat(LOGICAL_WIDTH)
    private let H = CGFloat(LOGICAL_HEIGHT)

    var body: some View {
        ZStack(alignment: .topLeading) {

            // Outgoing: full canvas (visible below the wipe line because the
            // incoming layer only covers the revealed top portion).
            outgoing()
                .frame(width: W, height: H)

            // Incoming: rendered at full size but frame-clipped to the top
            // `wipeY` pixels so only the revealed portion paints over outgoing.
            incoming()
                .frame(width: W, height: H)
                .frame(width: W, height: max(0, wipeY), alignment: .top)
                .clipped()
                .frame(width: W, height: H, alignment: .top)

            // 1 px bright white beam at the wipe boundary.
            if wipeY > 0 && wipeY < H {
                Color.crtWipeBeam
                    .frame(width: W, height: 1)
                    .frame(width: W, height: H, alignment: .top)
                    .offset(y: wipeY - 1)
            }
        }
        .frame(width: W, height: H)
        .clipped()
    }
}

// MARK: - Preview

#Preview {
    @Previewable @State var wipeY: CGFloat = 0

    ScanlineWipe(wipeY: wipeY) {
        // Fake outgoing: solid dim green
        Rectangle().fill(Color.crtDim).frame(width: 512, height: 342)
    } incoming: {
        // Fake incoming: dark background
        Rectangle().fill(Color.crtBackground).frame(width: 512, height: 342)
    }
    .onAppear {
        Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { t in
            wipeY += CGFloat(WIPE_SPEED)
            if wipeY >= 342 { t.invalidate() }
        }
    }
}

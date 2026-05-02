// Debug/SoundDebugView.swift
// Sound test panel — activated by Debug → Show Sound Test (Cmd+S).
//
// Owns its own SoundEngine instance (GameView is not visible while this is open).
// Shows diagnostic info for each of the 7 Megaroids sounds:
//   • Frame count and duration
//   • Raw byte range (pre-conversion)
//   • Sparkline of the first 200 PCM bytes
//   • [Play] button that bypasses priority and plays the sound directly
//
// Sparkline interpretation (signed conversion: Float(Int8(byte)) / 128):
//   byte  0   → 0.0  (silence / speaker at rest) — grey center line
//   byte  127 → +0.992 (positive) — green bar above center
//   byte  128 → −1.0  (negative, wraps for amp > 128) — red bar below center
//   byte  255 → −0.008 (barely negative) — faint red

import SwiftUI

// MARK: - Sparkline canvas

/// Renders the first N raw PCM bytes as signed amplitude bars.
/// Center line = byte 0 (silence in the signed interpretation).
/// Bars above center = positive (green); below = negative (red).
private struct SparklineView: View {
    let samples: [UInt8]

    private let barWidth: CGFloat = 2
    private let height:   CGFloat = 40

    var body: some View {
        Canvas { context, size in
            let n      = samples.count
            let center = size.height / 2
            let scale  = center / 1.0   // float −1…+1 → pixel units

            // Silence reference line
            context.stroke(
                Path { p in
                    p.move(to: CGPoint(x: 0, y: center))
                    p.addLine(to: CGPoint(x: size.width, y: center))
                },
                with: .color(.gray.opacity(0.5)),
                lineWidth: 0.5
            )

            for i in 0 ..< n {
                let floatVal = Float(Int8(bitPattern: samples[i])) / 128.0
                let x = CGFloat(i) * barWidth
                let pixH = CGFloat(floatVal) * scale   // positive = upward in math coords

                // SwiftUI Canvas: y increases downward, so positive amplitude = bar going UP.
                let barRect: CGRect
                if floatVal >= 0 {
                    barRect = CGRect(x: x, y: center - pixH, width: barWidth - 0.5, height: pixH)
                } else {
                    barRect = CGRect(x: x, y: center, width: barWidth - 0.5, height: -pixH)
                }
                context.fill(Path(barRect), with: .color(floatVal >= 0 ? .green : .red))
            }
        }
        .frame(width: CGFloat(samples.count) * barWidth, height: height)
    }
}

// MARK: - Per-sound row

private struct SoundRow: View {
    let diag:   SoundDiagnostic
    let engine: SoundEngine

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 16) {
                // ID badge
                Text("[\(diag.soundID)]")
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.primary)
                    .frame(width: 28, alignment: .leading)

                // Name
                Text(diag.name)
                    .font(.system(.body, design: .monospaced).bold())
                    .frame(width: 110, alignment: .leading)

                // Stats
                Group {
                    Text("\(diag.frameCount) smp")
                    Text(String(format: "%.0f ms", diag.durationMs))
                    Text("raw \(diag.rawMin)–\(diag.rawMax)")
                }
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.primary)
                .frame(width: 72, alignment: .leading)

                // Play button
                Button("▶ Play") {
                    if let id = SoundID(rawValue: diag.soundID) {
                        engine.directPlay(id)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                // Loop-test button — plays twice to check for seam clicks
                Button("▶▶ ×2") {
                    if let id = SoundID(rawValue: diag.soundID) {
                        engine.directPlayTwice(id)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            // Sparkline (scrollable if wider than frame)
            ScrollView(.horizontal, showsIndicators: false) {
                SparklineView(samples: diag.sparkline)
            }
            .frame(height: 44)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Main view

struct SoundDebugView: View {
    @State private var engine:      SoundEngine = SoundEngine()
    @State private var diagnostics: [Int: SoundDiagnostic] = [:]
    @State private var isLoaded:    Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("SOUND TEST")
                    .font(.system(.title2, design: .monospaced).bold())
                Spacer()
                Text("Cmd+S to close")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.primary)
            }
            .padding()
            .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            if !isLoaded {
                ProgressView("Building sound buffers…")
                    .padding()
            } else {
                // Conversion formula note
                HStack {
                    Image(systemName: "info.circle")
                    Text("Sparkline: signed bytes — green = +, red = −, silence at center.")
                    Spacer()
                    Text("22050 Hz · Float32 · mono")
                }
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.primary)
                .padding(.horizontal)
                .padding(.vertical, 6)

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(0..<8, id: \.self) { id in
                            if let diag = diagnostics[id] {
                                SoundRow(diag: diag, engine: engine)
                                    .padding(.horizontal)
                                if id < 7 { Divider().padding(.horizontal) }
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            engine.start()
            // Build PCM diagnostics on a background thread (no AVFoundation calls),
            // then add the WAV-based thrust diagnostic on the main thread.
            Task.detached(priority: .userInitiated) {
                let diags = buildAllSoundDiagnostics()
                await MainActor.run {
                    diagnostics = diags
                    if let td = engine.thrustDiagnostic() { diagnostics[7] = td }
                    isLoaded = true
                }
            }
        }
        .onDisappear {
            engine.stop()
        }
    }
}

#Preview {
    SoundDebugView()
        .frame(width: 640, height: 520)
}

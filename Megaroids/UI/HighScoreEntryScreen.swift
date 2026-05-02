// UI/HighScoreEntryScreen.swift
// High-score initials entry (512×342 logical pixels).
// 3-slot initials input with accepted character set and 30 s timeout.
// HighScoreEntryState owns the mutable input state; the view is purely display.
// AppShell routes key events to entryState.processKey(_:) and calls tick().

import SwiftUI

// MARK: - Key event type

enum EntryKeyEvent {
    case character(Character)
    case delete
    case returnKey
    case escape
}

// MARK: - Entry state

@Observable
final class HighScoreEntryState {

    var slots:      [Character?] = [nil, nil, nil]
    var activeSlot: Int = 0

    /// > 0 while empty-slot flash animation is running (decrements each tick).
    var flashTick:  Int = 0
    /// > 0 while counting down to 30 s timeout.
    var idleTick:   Int = 0

    /// Non-nil once all 3 slots are filled and Return has been confirmed.
    private(set) var submittedInitials: String? = nil

    // -------------------------------------------------------------------------
    // MARK: - 60 Hz driver
    // -------------------------------------------------------------------------

    func tick() {
        if flashTick > 0 { flashTick -= 1 }
        idleTick += 1
        if idleTick >= 1800 { autoSubmit() }  // 30 s timeout
    }

    // -------------------------------------------------------------------------
    // MARK: - Key processing
    // -------------------------------------------------------------------------

    func processKey(_ event: EntryKeyEvent) {
        idleTick = 0   // any input resets idle timer

        switch event {
        case .character(let ch):
            guard let upper = accepted(ch) else { return }
            slots[activeSlot] = upper
            if activeSlot < 2 { activeSlot += 1 }

        case .delete:
            if slots[activeSlot] != nil {
                slots[activeSlot] = nil
            } else if activeSlot > 0 {
                activeSlot -= 1
                slots[activeSlot] = nil
            }

        case .returnKey:
            // Fill any empty slots with space, then submit immediately.
            for i in slots.indices where slots[i] == nil { slots[i] = " " }
            submit()

        case .escape:
            autoSubmit()
        }
    }

    // -------------------------------------------------------------------------
    // MARK: - Reset (call before showing this screen)
    // -------------------------------------------------------------------------

    func reset() {
        slots             = [nil, nil, nil]
        activeSlot        = 0
        flashTick         = 0
        idleTick          = 0
        submittedInitials = nil
    }

    // -------------------------------------------------------------------------
    // MARK: - Private
    // -------------------------------------------------------------------------

    /// Returns the accepted character (uppercased where applicable), else nil.
    private func accepted(_ ch: Character) -> Character? {
        if ch == " " { return ch }   // space allowed as-is
        let up = Character(ch.uppercased())
        if up.isLetter           { return up }
        if up.isNumber           { return up }
        let specials: Set<Character> = ["!", "?", ".", "-", "_", "#", "@", "*", "+"]
        if specials.contains(up) { return up }
        return nil
    }

    private func submit() {
        let s = String(slots.map { $0 ?? "?" })
        submittedInitials = s
    }

    private func autoSubmit() {
        let hasRealChar = slots.contains { $0 != nil && $0 != " " }
        if hasRealChar {
            for i in slots.indices where slots[i] == nil { slots[i] = " " }
        } else {
            slots = ["?", "?", "?"]
        }
        submit()
    }
}

// MARK: - View

struct HighScoreEntryScreen: View {

    let score:      Int
    let wave:       Int
    let rank:       Int
    let entryState: HighScoreEntryState
    let tick:       Int

    private let W = CGFloat(LOGICAL_WIDTH)
    private let H = CGFloat(LOGICAL_HEIGHT)

    // Slot geometry (spec: 24×22 logical px each, 20 px gaps).
    private let slotW:    CGFloat = 24
    private let slotH:    CGFloat = 22
    private let slotGap:  CGFloat = 20
    private let slotsTopY: CGFloat = 178

    // x-origin of slot 0 (centred: (512 − 3×24 − 2×20) / 2 = 200).
    private var slot0X: CGFloat {
        (W - slotW * 3 - slotGap * 2) / 2
    }

    var body: some View {
        Canvas { ctx, _ in
            ctx.fill(Path(CGRect(x: 0, y: 0, width: W, height: H)),
                     with: .color(.crtBackground))

            drawHeader(ctx)
            drawScoreInfo(ctx)
            drawPromptLabel(ctx)
            drawSlots(ctx)
            drawCursor(ctx)
            drawHint(ctx)

            CRTRenderer.drawScanlines(in: ctx, width: W, height: H)
        }
        .frame(width: W, height: H)
    }

    // -------------------------------------------------------------------------
    // MARK: - Draw sections
    // -------------------------------------------------------------------------

    private func drawHeader(_ ctx: GraphicsContext) {
        ctx.draw(crt("═ HIGH SCORE! ═", 16),
                 at: CGPoint(x: W / 2, y: 36), anchor: .center)
    }

    private func drawScoreInfo(_ ctx: GraphicsContext) {
        // Centre the label/value pairs on screen by anchoring both sides
        // relative to W/2: labels right-align just left of centre, values
        // left-align just right of centre.  Every row is centred regardless
        // of differing label or value lengths.
        let cx     = W / 2
        let colGap: CGFloat = 6   // px between the colon and the value

        let rows: [(String, String)] = [
            ("YOUR SCORE:", String(format: "%06d", score)),
            ("WAVE:",       "\(wave)"),
            ("RANK:",       "#\(rank)"),
        ]
        for (i, (label, value)) in rows.enumerated() {
            let y = 96.0 + CGFloat(i) * 22
            ctx.draw(crt(label, 11), at: CGPoint(x: cx - colGap, y: y), anchor: .trailing)
            ctx.draw(crt(value, 11), at: CGPoint(x: cx + colGap, y: y), anchor: .leading)
        }
    }

    private func drawPromptLabel(_ ctx: GraphicsContext) {
        ctx.draw(crt("ENTER YOUR INITIALS", 12),
                 at: CGPoint(x: W / 2, y: 160), anchor: .center)
    }

    private func drawSlots(_ ctx: GraphicsContext) {
        // Active slot border blinks on a 40-tick cycle (20 visible, 20 hidden).
        let activeBorderVisible = (tick / 20) % 2 == 0

        // Empty-slot flash: blinks at 10-tick intervals while flashTick > 0.
        let flashOn = entryState.flashTick > 0 && (entryState.flashTick / 10) % 2 == 0

        for i in 0..<3 {
            let x = slot0X + CGFloat(i) * (slotW + slotGap)
            let rect = CGRect(x: x, y: slotsTopY, width: slotW, height: slotH)
            let path = Path(roundedRect: rect, cornerRadius: 2)

            // Fill
            ctx.fill(path, with: .color(.crtBackground))

            // Border color
            let isEmpty = entryState.slots[i] == nil
            let isActive = i == entryState.activeSlot

            let borderColor: Color
            if isActive {
                borderColor = activeBorderVisible ? .crtPrimary : .crtBackground
            } else if isEmpty && flashOn {
                borderColor = .white
            } else {
                borderColor = .crtPrimary
            }

            ctx.stroke(path, with: .color(borderColor), lineWidth: 1)

            // Character
            if let ch = entryState.slots[i] {
                ctx.draw(crt(String(ch), 13),
                         at: CGPoint(x: rect.midX, y: rect.midY), anchor: .center)
            }
        }
    }

    private func drawCursor(_ ctx: GraphicsContext) {
        let i   = entryState.activeSlot
        let cx  = slot0X + CGFloat(i) * (slotW + slotGap) + slotW / 2
        let y   = slotsTopY + slotH + 8
        ctx.draw(crt("▲", 10), at: CGPoint(x: cx, y: y), anchor: .center)
    }

    private func drawHint(_ ctx: GraphicsContext) {
        ctx.draw(crt("Return: confirm   Delete: backspace", 9),
                 at: CGPoint(x: W / 2, y: 240), anchor: .center)
        ctx.draw(crt("Escape: skip", 9),
                 at: CGPoint(x: W / 2, y: 256), anchor: .center)
    }

    // -------------------------------------------------------------------------
    // MARK: - Helpers
    // -------------------------------------------------------------------------

    private func crt(_ s: String, _ size: CGFloat) -> Text {
        Text(s)
            .font(.custom("VCROSDMono", size: size))
            .foregroundStyle(Color.crtPrimary)
    }
}

// MARK: - Preview

#Preview {
    @Previewable @State var tick = 0
    let state = HighScoreEntryState()

    return HighScoreEntryScreen(score: 87200, wave: 9, rank: 3,
                                entryState: state, tick: tick)
        .onAppear {
            Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { _ in
                tick  += 1
                state.tick()
            }
        }
}

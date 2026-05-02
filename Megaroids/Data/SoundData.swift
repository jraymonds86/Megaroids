// Data/SoundData.swift
// Sound amplitude envelopes (pamp) and period tables (pl) from Megaroids.c.
//
// SOURCE OF TRUTH: Megaroids.c — do not hand-edit values here.
// If a sound is incorrect, fix Megaroids.c first, then update this file.
//
// Algorithm (from Megaroids.c open_sound() + do_sound()):
//
//   open_sound(): for each sound, iterate pamp pairs (count, amp); for each of
//   `count` iterations, use an LFSR rand(tblpolyl[i]) to decide whether to emit
//   ±amplitude or 0, producing a sound_list of amplitude samples.
//
//   do_sound(): called at 60 Hz; reads one period from pl[] per tick, then fills
//   370 hardware samples by holding each sound_list amplitude for `period` ticks,
//   stepping to the next when the period expires.
//
//   buildAllSoundBuffers() re-implements both steps in Swift, producing a
//   Float32 AVAudioPCMBuffer for each sound at 22050 Hz.
//
// Deviation note: Megaroids.c initialises `int temp = 0` in open_sound().
// With poly == 1 (bump/saucer/newship sounds), rand() always returns 0xFF,
// so the amplitude sample is always computed as (-temp & 0xFF) * amp / 256.
// When temp starts at 0, every sample is 0 — silence.  The original Mac
// sounds were clearly audible square-wave envelopes, implying the 68k C
// compiler left temp in a non-zero register state (undefined-behaviour).
// We initialise temp = 1 to reproduce the intended square-wave character.

import AVFoundation

// MARK: - Amplitude envelopes (pamp arrays)
// Index order matches tblpamp[]: [LBUMP, HBUMP, SHOT, EXPL, BSAUCER, LSAUCER, NEWSHIP]
// Format per entry: (repeat_count, amplitude) pairs, terminated by (0, 0).

// LBUMP_SOUND (0) — pamp6: decaying low-frequency bass thump
let pamp_lowBump: [UInt8] = [
    6,128, 6,120, 6,112, 6,104, 6,96, 6,88,
    6,80,  6,72,  6,64,  6,56,  6,48, 6,40, 6,32,
    6,24,  6,16,  6,8, 0,0
]

// HBUMP_SOUND (1) — pamp7: identical envelope, higher pitch (pl period = 60 vs 62)
let pamp_highBump: [UInt8] = [
    6,128, 6,120, 6,112, 6,104, 6,96, 6,88,
    6,80,  6,72,  6,64,  6,56,  6,48, 6,40, 6,32,
    6,24,  6,16,  6,8, 0,0
]

// SHOT_SOUND (2) — pamp2: rising then decaying fire sound
let pamp_shot: [UInt8] = [
    85,64, 70,128, 58,64, 54,32, 48,32, 43,16,
    39,8,  36,4,   30,2,  30,0, 0,0
]

// EXPL_SOUND (3) — pamp1: sustained explosion envelope
let pamp_explosion: [UInt8] = [
    20,128, 20,112, 20,96, 20,80, 20,64,
    20,48,  30,32,  30,24, 30,16, 30,12, 30,8,
    10,0, 0,0
]

// BSAUCER_SOUND (4) — pamp3: big saucer drone
let pamp_bigSaucer: [UInt8] = [
    125,200, 0,0
]

// LSAUCER_SOUND (5) — pamp4: little saucer drone (higher pitch)
let pamp_littleSaucer: [UInt8] = [
    250,200, 70,200, 0,0
]

// NEWSHIP_SOUND (6) — pamp5: new-ship fanfare (two tones alternating)
let pamp_newShip: [UInt8] = [
    170,255, 190,255, 35,0,
    170,255, 190,255, 35,0,
    170,255, 200,255, 0,0
]

// MARK: - Period tables (pl arrays)
// Each entry: hardware samples per amplitude step for one 60 Hz tick.
// Index order matches tblpl[]: [LBUMP, HBUMP, SHOT, EXPL, BSAUCER, LSAUCER, NEWSHIP]

// pl6 — 16 ticks, period 62 → f ≈ 179 Hz bass thump
let pl_lowBump: [UInt8] = [
    62,62,62,62,62,62,62,62,62,62,62,62,62,62,62,62
]

// pl7 — 16 ticks, period 60 → f ≈ 185 Hz (slightly higher than LBUMP)
let pl_highBump: [UInt8] = [
    60,60,60,60,60,60,60,60,60,60,60,60,60,60,60,60
]

// pl2 — 23 ticks, rising period (shorter = higher pitch; sweeps downward)
let pl_shot: [UInt8] = [
    8,9,10,11,12,13,14,15,16,17,18,19,20,21,
    22,23,24,25,26,27,28,29,30
]

// pl1 — 38 ticks, constant period 36 → f ≈ 308 Hz noise burst
let pl_explosion: [UInt8] = [
    36,36,36,36,36,36,36,36,36,36,36,36,36,
    36,36,36,36,36,36,36,36,36,36,36,36,
    36,36,36,36,36,36,36,36,36,36,36,36,36
]

// pl3 — 11 ticks, oscillating period → warbling big saucer
let pl_bigSaucer: [UInt8] = [
    35,34,33,32,31,30,31,32,33,34,35
]

// pl4 — 11 ticks, oscillating period (shorter) → higher-pitch little saucer
let pl_littleSaucer: [UInt8] = [
    15,14,13,12,11,10,11,12,13,14,15
]

// pl5 — 50 ticks, alternating short/long periods → two-tone fanfare
let pl_newShip: [UInt8] = [
    10,10,10,10,10,10,10,10,10,10,
    148,148,148,148,148,148,148,148,148,148,
    10,10,10,10,10,10,10,10,10,10,
    148,148,148,148,148,148,148,148,148,148,
    10,10,10,10,10,10,10,10,10,10
]

// MARK: - LFSR polynomial coefficients (tblpolyl)
// Index order: [LBUMP, HBUMP, SHOT, EXPL, BSAUCER, LSAUCER, NEWSHIP]
// poly == 1  → rand() always returns 0xFF → square-wave (pure tone)
// poly > 1   → proper LFSR noise modulation
let tblpolyl: [UInt16] = [1, 1, 8, 0x4000, 1, 1, 1]

// MARK: - Hardware constants

/// Mac hardware: 370 samples/tick × 60 Hz = 22,200 Hz.
/// We use 22050 Hz (standard) — pitch difference < 1%.
nonisolated let kSoundSampleRate: Double = 22050.0

/// Samples per 60 Hz tick in the Mac hardware sound buffer.
nonisolated private let kSndBufLen = 370

// MARK: - LFSR pseudo-random number generator (Megaroids.c rand())

/// Mutates `randat` in place; returns low 8 bits of updated state.
/// When pcl == 1, always returns 0xFF (condition always true → square wave).
///
/// randat and pcl are UInt16 to match the original Megamax C `unsigned` type on
/// 68K Mac (16-bit int).  Using UInt32 produces a different LFSR sequence because:
///   • The initial seed 87367 truncates to 21831 in 16-bit (0x5547 vs 0x15547).
///   • `-pcl` two's-complement negation differs in width (e.g. -0x4000 = 0xC000
///     in 16-bit vs 0xFFFFC000 in 32-bit), changing the feedback AND mask.
nonisolated private func cRand(pcl: UInt16, randat: inout UInt16) -> UInt8 {
    guard pcl > 1 else { return 0xFF }
    let t1 = randat
    randat >>= 1                    // logical right shift (UInt16)
    let t2 = randat >> 1
    if (t1 ^ t2) & 1 == 0 {
        randat |= pcl
    } else {
        // Megaroids.c: randat &= -pcl, but the scanned source likely has a
        // transcription error: the operator should be ~ (bitwise complement),
        // not - (two's-complement negation).  With -pcl (e.g. -8 = 0xFFF8),
        // randat degenerates toward 0 after ~13 calls, producing a soundList
        // of almost all zeros → a single click.  With ~pcl (e.g. ~8 = 0xFFF7),
        // only the feedback bit is toggled → proper pseudo-random sequence.
        randat &= ~pcl
    }
    return UInt8(randat & 0xFF)
}

// MARK: - open_sound() equivalent

/// Build the amplitude stream (sound_list) for one sound via the Megaroids.c
/// open_sound() algorithm.
///
/// - Parameters:
///   - pamp:   Amplitude envelope pairs (count, amp) terminated by (0, 0).
///   - poly:   LFSR polynomial coefficient (tblpolyl entry).
///   - randat: Shared LFSR state, reset to 87367 per sound.
nonisolated private func buildSoundList(pamp: [UInt8], poly: UInt16,
                                        randat: inout UInt16) -> [UInt8] {
    var soundList: [UInt8] = []

    // See deviation note at top of file: temp = 1 (not 0) to produce audible
    // square-wave output for poly == 1 sounds.
    var temp: Int32 = 1

    var i = 0
    while i < pamp.count {
        let count = Int(pamp[i]); i += 1
        guard count != 0 else { break }      // (0, 0) terminator
        let amp = Int32(pamp[i])             // amplitude for this group

        for _ in 0 ..< count {
            let r = cRand(pcl: poly, randat: &randat)
            if r & 1 != 0 {
                // Megaroids.c: *psound_list++ = (((temp = -temp) & 0xff) * amp) / 0x100
                temp = -temp
                let masked = Int32(bitPattern: UInt32(bitPattern: temp) & 0xFF)
                let value  = (masked * amp) / 0x100
                soundList.append(UInt8(bitPattern: Int8(truncatingIfNeeded: value)))
            } else {
                soundList.append(0)
            }
        }
        i += 1      // skip amplitude byte; next iteration reads next count
    }
    return soundList
}

// MARK: - do_sound() equivalent

/// Simulate Megaroids.c do_sound() for all ticks, producing the final PCM
/// byte stream (unsigned 8-bit, Mac format: 128 = silence).
///
/// The M68K assembly inner loop is reproduced in Swift.  Key semantics:
///   D0 = samples remaining in hardware buffer (counts down from 369 to -1).
///   D1 = period for this tick (read fresh each tick from pl[]).
///   D2 = period countdown (carries across ticks).
///   D3 = current amplitude sample (carries across ticks).
///   A1 = index into soundList (carries across ticks).
///
///   DBEQ D0, LOOP: if Z clear (D2 != 0), decrement D0 and branch unless -1.
///                  if Z set   (D2 == 0), fall through (D0 NOT decremented).
///   BNE  DONE:     branch if Z clear = buffer full mid-period.
///   DBF  D0, LOOP: after period-reset, always decrement D0 and loop.
nonisolated private func buildPCMBytes(soundList: [UInt8], pl: [UInt8]) -> [UInt8] {
    guard !soundList.isEmpty, !pl.isEmpty else { return [] }

    var pcm = [UInt8]()
    pcm.reserveCapacity(pl.count * kSndBufLen)

    // init_sound() state
    var psoundIdx = 1                         // save_psound = tblsound[i] + 1
    var oldv = Int32(soundList[0])            // oldv = *tblsound[i]
    var pcount = Int(pl[0])                   // pcount = first period

    for tick in 0 ..< pl.count {
        let period = Int(pl[tick])            // period = *save_per++

        var D0 = kSndBufLen - 1              // 369
        let D1 = period
        var D2 = pcount
        var D3 = oldv
        var A1 = psoundIdx

        loop: while true {
            // Output current amplitude sample (D3 as unsigned byte)
            pcm.append(UInt8(bitPattern: Int8(truncatingIfNeeded: D3)))

            D2 -= 1
            if D2 != 0 {
                // DBEQ: Z clear → decrement D0, branch if D0 != -1
                D0 -= 1
                if D0 < 0 { break loop }   // buffer full (BNE taken)
                // else continue to top of LOOP
            } else {
                // DBEQ: Z set → fall through without touching D0
                // BNE: Z set → not taken; fall through to period-expired code
                D2 = D1                     // reset period count to D1
                // Read next amplitude from soundList
                if A1 < soundList.count {
                    D3 = Int32(soundList[A1]); A1 += 1
                }
                // DBF D0, LOOP: always decrement D0, branch if D0 != -1
                D0 -= 1
                if D0 < 0 { break loop }   // buffer full after period reset
                // else continue to top of LOOP
            }
        }

        // Save carry-over state for next tick
        pcount    = D2
        oldv      = D3
        psoundIdx = A1
    }

    return pcm
}

// MARK: - Sound table (shared definition for public APIs)

nonisolated private let soundDefs: [(name: String, pamp: [UInt8], pl: [UInt8], poly: UInt16)] = [
    ("lowBump",      pamp_lowBump,      pl_lowBump,      tblpolyl[0]),
    ("highBump",     pamp_highBump,     pl_highBump,     tblpolyl[1]),
    ("shot",         pamp_shot,         pl_shot,         tblpolyl[2]),
    ("explosion",    pamp_explosion,    pl_explosion,    tblpolyl[3]),
    ("bigSaucer",    pamp_bigSaucer,    pl_bigSaucer,    tblpolyl[4]),
    ("littleSaucer", pamp_littleSaucer, pl_littleSaucer, tblpolyl[5]),
    ("newShip",      pamp_newShip,      pl_newShip,      tblpolyl[6]),
]

/// Build raw PCM bytes for one sound (shared by both buffer and diagnostic builders).
nonisolated private func buildRawBytes(pamp: [UInt8], pl: [UInt8], poly: UInt16) -> [UInt8] {
    // Megaroids.c open_sound() sets randat = 87367 per sound.
    // On 68K Mac, `unsigned` is 16-bit, so 87367 truncates to 87367 & 0xFFFF = 21831.
    var randat: UInt16 = 21831
    let soundList = buildSoundList(pamp: pamp, poly: poly, randat: &randat)
    return buildPCMBytes(soundList: soundList, pl: pl)
}

// MARK: - Diagnostic data (no AVFoundation dependency)

/// Per-sound diagnostic snapshot for the Sound Debug view.
struct SoundDiagnostic {
    let name:       String
    let soundID:    Int
    let frameCount: Int
    let durationMs: Double      // frameCount / kSoundSampleRate * 1000
    let rawMin:     UInt8       // lowest byte value in the PCM stream
    let rawMax:     UInt8       // highest byte value in the PCM stream
    /// First min(200, frameCount) raw PCM bytes for the sparkline.
    /// Values are raw Mac unsigned bytes (128 = silence, 0 = max neg, 255 = max pos).
    let sparkline:  [UInt8]
}

/// Build diagnostic info for all 7 sounds without creating AVAudioPCMBuffers.
/// Safe to call on any thread; no AVFoundation involvement.
nonisolated func buildAllSoundDiagnostics() -> [Int: SoundDiagnostic] {
    var result: [Int: SoundDiagnostic] = [:]
    for (i, def) in soundDefs.enumerated() {
        let raw = buildRawBytes(pamp: def.pamp, pl: def.pl, poly: def.poly)
        guard !raw.isEmpty else { continue }
        result[i] = SoundDiagnostic(
            name:       def.name,
            soundID:    i,
            frameCount: raw.count,
            durationMs: Double(raw.count) / kSoundSampleRate * 1000.0,
            rawMin:     raw.min()!,
            rawMax:     raw.max()!,
            sparkline:  Array(raw.prefix(200))
        )
    }
    return result
}

// MARK: - AVAudioPCMBuffer builder

/// Build an AVAudioPCMBuffer for one sound.
/// - Parameters:
///   - pamp:   Amplitude envelope (pamp array).
///   - pl:     Period table (pl array).
///   - poly:   LFSR polynomial (tblpolyl entry).
///   - looping: When `true`, trim the buffer to natural zero-crossing boundaries
///              instead of applying a fade.  Use this for saucer buffers played via
///              AVAudioPlayerNode `.loops` in SoundEngine — the trimmed buffer starts
///              and ends at exactly 0.0 (silence samples of the square wave), so the
///              loop seam is seamless with no fade dip and no click.
///              Pass `false` (default) for sound-board / one-shot playback.
func buildSoundBuffer(pamp: [UInt8], pl: [UInt8], poly: UInt16, looping: Bool = false) -> AVAudioPCMBuffer? {
    guard let format = AVAudioFormat(
        commonFormat:  .pcmFormatFloat32,
        sampleRate:    kSoundSampleRate,
        channels:      1,
        interleaved:   false
    ) else { return nil }

    let rawBytes = buildRawBytes(pamp: pamp, pl: pl, poly: poly)
    guard !rawBytes.isEmpty else { return nil }

    guard let buffer = AVAudioPCMBuffer(
        pcmFormat:     format,
        frameCapacity: AVAudioFrameCount(rawBytes.count)
    ) else { return nil }

    buffer.frameLength = AVAudioFrameCount(rawBytes.count)
    let chan = buffer.floatChannelData![0]

    // Convert Mac PCM bytes → Float32.
    //
    // The open_sound() algorithm outputs raw amplitude bytes where:
    //   0         = "speaker off" / silence between pulses
    //   1 … ~amp  = positive pulse amplitude
    //
    // Bytes must therefore be normalised as unsigned offsets from silence (0),
    // not from Mac DAC centre (128).  Mapping byte / 128.0 gives:
    //   0   → 0.0   (silence) ✓  no start/end click
    //   127 → 0.992 (near max, for amp ≤ 128 sounds like LBUMP/SHOT/EXPL) ✓
    //   199 → 1.555 → soft-clips to 1.0 (BSAUCER/LSAUCER — loud, correct pitch) ✓
    //   253 → 1.977 → soft-clips to 1.0 (NEWSHIP — loud fanfare) ✓
    //
    // Previous attempts:
    //   (byte − 128) / 128  maps byte 0 → −1.0, creating a −1.0 DC offset
    //                       during silent portions → start/end click, SHOT sounds
    //                       like two pops only.
    //   Int8(bitPattern:)/128 maps byte 253 → −0.023, making NEWSHIP nearly silent.
    for i in 0 ..< rawBytes.count {
        chan[i] = Float(rawBytes[i]) / 128.0
    }

    // Smooth buffer boundaries for high-amplitude poly=1 sounds (bigSaucer,
    // littleSaucer, newShip).  These waveforms start at full amplitude
    // (bytes 199–253 → Float > 1.0 after / 128.0), producing a full-amplitude
    // step from silence (0.0) at the buffer edge = audible click without treatment.
    //
    // The condition rawBytes.max() > 128 selects exactly these three sounds:
    //   lowBump / highBump  max byte ≈ 7    (amp decays 128→8, max = 255×8/256 = 7)
    //   shot / explosion    max byte ≤ 127  (amp ≤ 128, max = 255×128/256 = 127)
    //   bigSaucer / littleSaucer  max byte = 199  > 128
    //   newShip             max byte = 253  > 128
    //
    // Two strategies depending on `looping`:
    //
    //   false (default / sound board): apply a 441-sample linear fade-in and
    //         fade-out.  Fully inaudible at 20 ms; eliminates edge clicks for
    //         one-shot play.  Also runs the internal silence de-clicker for newShip.
    //
    //   true  (in-game saucer .loops):  trim to natural zero-crossing boundaries.
    //         The saucer waveform is a pure square wave — each sample is exactly
    //         0.0 (silence) or ~1.55 (pulse).  The raw PCM always begins with a
    //         high-amplitude run (temp=1 → first soundList entry = 199).
    //
    //         Trim strategy for gapless manual re-scheduling:
    //           • No leading trim — buffer starts at chan[0] = first HIGH sample
    //             (raw PCM always begins with amplitude 199; temp=1 → soundList[0]=199).
    //           • Two-pass backward trim to end of last COMPLETE cycle:
    //               Pass 1: skip any trailing zero run (buffer may end mid-zero at a
    //                       tick boundary; a partial run would give a mismatched
    //                       silence period at the seam).
    //               Pass 2: skip the trailing high run that preceded it.
    //               Result: trimEnd = one past the last zero of the last complete cycle.
    //           • Loop seam: [0 (end)] → [199 (start)] = natural zero→high cycle start.
    //             No period mismatch, no phase discontinuity.
    //
    //         Why not .loops: AVAudioPlayerNode .loops routes the loop seam through
    //         the SRC pipeline as a boundary condition, producing a faint but persistent
    //         click regardless of buffer content.  Manually scheduling identical buffers
    //         back-to-back concatenates them at the sample level — truly gapless.
    //
    //         Previous failed attempts:
    //           • 16-sample fade: V-shaped dip (1.4 ms) audible as click every ~185 ms.
    //           • Trim to [0 start, 0 end]: doubled silence at seam = skipped beat.
    //           • Trim to [0 start, 199 end]: high→zero seam OK but leading zero of
    //             next tile has period P0=35 while preceding high may have period Pk≠35
    //             → phase discontinuity at every tile seam = click every ~185 ms.
    //           • 64× tiling: same click at same rate — it was tile seams, not .loops.
    if (rawBytes.max() ?? 0) > 128 {
        if looping {
            // Two-pass backward trim — see comment above.
            let n = rawBytes.count
            var trimEnd = n
            while trimEnd > 0 && chan[trimEnd - 1] == 0.0 { trimEnd -= 1 }  // pass 1
            while trimEnd > 0 && chan[trimEnd - 1] != 0.0 { trimEnd -= 1 }  // pass 2
            if trimEnd > 0 && trimEnd < n {
                // No leading trim: trimStart = 0.  Just shorten the frame length.
                buffer.frameLength = AVAudioFrameCount(trimEnd)
            }
        } else {
            // One-shot / sound-board: standard 441-sample fade-in and fade-out.
            let fadeLen = min(441, rawBytes.count / 4)
            for i in 0 ..< fadeLen {
                let t = Float(i) / Float(fadeLen)
                chan[i]                      *= t   // fade-in:  0 → full amplitude
                chan[rawBytes.count - 1 - i] *= t   // fade-out: full amplitude → 0
            }

            // Internal silence de-clicker — newShip only.
            //
            // newShip has three loud sections separated by silence groups of 35 pamp
            // iterations (≈ 3700 samples).  The first silence group has an odd count,
            // which flips `temp`, inverting the phase of the sections that follow.
            // The inverted sections end at byte 253 (high amplitude) rather than 0,
            // so the PCM makes abrupt 1.0→0.0 and 0.0→1.0 steps at the silence
            // boundaries — audible as mid-buffer clicks.
            //
            // Detection: a contiguous zero run of ≥ 500 samples is a silence group.
            // The loudest period-zero half-cycles are ≤ 148 samples (period=148
            // half-cycle), safely below the threshold.  bigSaucer/littleSaucer have no
            // internal silence groups so even if !looping they find nothing here.
            //
            // Fix: apply a short linear ramp over `innerFade` samples at each side of
            // every detected silence region.
            let innerFade  = min(fadeLen, 220)   // ≈ 10 ms — gentler than the edge fade
            let silThresh  = 500                 // minimum zero-run length = silence group
            let n          = rawBytes.count
            var i          = fadeLen             // start search after the global fade-in

            while i < n - fadeLen {
                guard chan[i] == 0.0 else { i += 1; continue }
                let silStart = i
                var j = silStart + 1
                while j < n && chan[j] == 0.0 { j += 1 }
                let silEnd = j
                let runLen = silEnd - silStart
                if runLen >= silThresh {
                    let foStart = max(fadeLen, silStart - innerFade)
                    for k in foStart ..< silStart {
                        let dist = silStart - k
                        chan[k] *= Float(dist) / Float(innerFade + 1)
                    }
                    let fiEnd = min(n - fadeLen, silEnd + innerFade)
                    for k in silEnd ..< fiEnd {
                        let dist = k - silEnd + 1
                        chan[k] *= Float(dist) / Float(innerFade + 1)
                    }
                    i = fiEnd
                } else {
                    i = silEnd
                }
            }
        }
    }

    return buffer
}

/// Build AVAudioPCMBuffers for all 7 sounds (standard 441-sample fades).
/// Returned dict is keyed by SoundID.rawValue (0–6).
func buildAllSoundBuffers() -> [Int: AVAudioPCMBuffer] {
    var result: [Int: AVAudioPCMBuffer] = [:]
    for (i, def) in soundDefs.enumerated() {
        if let buf = buildSoundBuffer(pamp: def.pamp, pl: def.pl, poly: def.poly) {
            result[i] = buf
            logger.log("Sound[\(i)] \(def.name): \(buf.frameLength) samples built",
                       level: .debug)
        } else {
            logger.log("Sound[\(i)] \(def.name): buffer build failed", level: .info)
        }
    }
    return result
}

/// Build single-tile loop buffers for bigSaucer and littleSaucer (~185 ms each).
///
/// SoundEngine manually re-schedules these tiles back-to-back (3 copies pre-queued,
/// completion handler refills the queue) to produce gapless looping without using
/// AVAudioPlayerNode `.loops`.
///
/// Each tile starts at the first HIGH sample (199) and ends at the last ZERO of
/// the last complete square-wave cycle.  Consecutively scheduled copies produce
/// the seam [0 end → 199 start] — the natural zero→high cycle start — at the
/// sample level, with no SRC pipeline involvement.
///
/// Keyed by SoundID.rawValue (4 = bigSaucer, 5 = littleSaucer).
func buildSaucerLoopBuffers() -> [Int: AVAudioPCMBuffer] {
    var result: [Int: AVAudioPCMBuffer] = [:]
    let saucerIndices: Set<Int> = [4, 5]
    for (i, def) in soundDefs.enumerated() where saucerIndices.contains(i) {
        if let buf = buildSoundBuffer(pamp: def.pamp, pl: def.pl, poly: def.poly, looping: true) {
            let ms = String(format: "%.0f", Double(buf.frameLength) / kSoundSampleRate * 1000)
            logger.log("Sound[\(i)] \(def.name) loop tile: \(buf.frameLength) samples (\(ms) ms)",
                       level: .debug)
            result[i] = buf
        }
    }
    return result
}

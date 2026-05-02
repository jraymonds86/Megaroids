// Audio/SoundEngine.swift
// Polyphonic sound engine for Megaroids.
//
// ARCHITECTURE DEPARTURE FROM Megaroids.c
// ─────────────────────────────────────────────────────────────────────────────
// Original (1984 Mac 512K):
//   - One hardware audio channel driven by a 60 Hz interrupt (do_sound()).
//   - setasound(id): preempt currently playing sound if newPriority >= current.
//   - setbsound(id): preempt if newPriority > current (strict).
//   - Result: only one sound plays at a time; the saucer drone silences shots,
//     explosions, and the heartbeat entirely.
//
// Modern (this implementation):
//   - 7 AVAudioPlayerNode instances, one per SoundID, all connected to a shared
//     AVAudioMixerNode and mixed in hardware at zero CPU cost.
//   - No priority system — all sounds play simultaneously and overlap freely.
//   - Per-sound volume constants (see `volumes` below) replace priority-based
//     muting; balance is tunable without code structure changes.
//   - Saucer sounds use AVAudioPlayerNode's `.loops` option on their dedicated
//     node — zero-gap looping with no stop/start artifacts.
//   - NSLock removed: no completion callbacks use shared mutable state;
//     `saucerLoopID` is only touched on the main thread (game loop).
//
// Rationale: the single-channel model required player.stop()+play() on every
// sound switch, producing audible clicks through macOS's ≈23 ms hardware I/O
// buffer. Full polyphony eliminates this, and gives richer gameplay audio —
// asteroid explosions and player shots are now audible even while the saucer
// drones.
//
// The Sound Debug panel (Cmd+S) remains the authoritative reference for each
// sound's correct character in isolation.
// ─────────────────────────────────────────────────────────────────────────────

import AVFoundation

// MARK: - SoundID

/// Sound identifiers, ordered by original Megaroids.c priority (rawValue).
/// rawValue == Megaroids.c constant (e.g. LBUMP_SOUND = 0, NEWSHIP_SOUND = 6).
/// The priority ordering is retained as documentation even though the polyphonic
/// engine no longer enforces it.
enum SoundID: Int, Comparable, CaseIterable {
    case lowBump      = 0   // LBUMP_SOUND  — heartbeat low tone
    case highBump     = 1   // HBUMP_SOUND  — heartbeat high tone
    case shot         = 2   // SHOT_SOUND   — player / alien fire
    case explosion    = 3   // EXPL_SOUND   — asteroid / ship death
    case bigSaucer    = 4   // BSAUCER_SOUND— large alien drone (loops)
    case littleSaucer = 5   // LSAUCER_SOUND— small alien drone (loops)
    case newShip      = 6   // NEWSHIP_SOUND— extra-ship fanfare
    case thrust       = 7   // THRUST_SOUND — engine loop (WAV, not PCM-generated)

    static func < (lhs: SoundID, rhs: SoundID) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

// MARK: - SoundEngine

/// Polyphonic audio engine — one AVAudioPlayerNode per SoundID.
///
/// All sounds mix simultaneously via AVAudioEngine's internal mixer.
/// Saucer drones loop indefinitely via `.loops` on their dedicated node.
/// One-shot sounds (bumps, shot, explosion, newShip) play independently;
/// re-triggering the same sound stops the in-progress play and restarts it.
///
/// Thread safety: all public methods are called on the main thread (60 Hz game
/// loop).  No audio-thread callbacks are used, so no locking is required.
@MainActor
final class SoundEngine {

    // MARK: - AVFoundation objects

    private let engine = AVAudioEngine()

    /// One player per sound — allows simultaneous playback of all sounds.
    private var players: [Int: AVAudioPlayerNode] = [:]

    /// Standard buffers (441-sample fades) — one-shot / sound-board playback.
    private var buffers: [Int: AVAudioPCMBuffer] = [:]

    /// Single-tile loop buffers for bigSaucer and littleSaucer (~185 ms each).
    /// Trimmed so each tile starts at the first HIGH sample (199) and ends at the
    /// last ZERO of the last complete square-wave cycle.  SoundEngine schedules
    /// these back-to-back manually; consecutively queued buffers are concatenated
    /// at the sample level by AVAudioEngine — no SRC pipeline involvement, truly
    /// gapless.  See startSaucerLoop() / continueSaucerLoop().
    private var loopBuffers: [Int: AVAudioPCMBuffer] = [:]

    // MARK: - Per-sound volume tunables
    //
    // These replace the original priority-based muting.  Adjust to taste after
    // listening; no structural code changes are needed.
    //
    // DEPARTURE FROM Megaroids.c: the original had no per-sound volume — a sound
    // either played at full amplitude or was silenced entirely by priority.

    private let volumes: [Int: Float] = [
        SoundID.lowBump.rawValue:       0.55,   // background rhythm — present, not dominant
        SoundID.highBump.rawValue:      0.55,   // same
        SoundID.shot.rawValue:          0.70,   // action feedback — clear, not piercing
        SoundID.explosion.rawValue:     0.85,   // impactful — should cut through the mix
        SoundID.bigSaucer.rawValue:     0.65,   // danger drone — audible under other sounds
        SoundID.littleSaucer.rawValue:  0.65,   // same
        SoundID.newShip.rawValue:       0.90,   // significant event — should be clearly heard
        SoundID.thrust.rawValue:        0.70,   // engine loop — tuneable
    ]

    // MARK: - Saucer loop state (main-thread only — no lock needed)

    /// Non-nil while a saucer is looping.  Guards continueSaucerLoop() so the
    /// completion callback stops re-queuing after stopSaucerLoop() is called.
    private var saucerLoopID: SoundID? = nil

    // MARK: - Thrust loop state (main-thread only — no lock needed)

    /// True while the thrust key is held.  Guards enqueueThrustTile() callbacks.
    private var thrustShouldLoop = false
    /// Count of thrust buffers currently scheduled in the AVAudioEngine queue.
    /// Incremented before scheduleBuffer, decremented in the .dataConsumed callback.
    private var thrustLoopDepth  = 0

    // MARK: - Hyperspace state (main-thread only — no lock needed)

    /// Dedicated player for hyperspace.mp3 — kept separate from the SoundID pool
    /// because it needs a one-shot completion callback to gate ship reappearance.
    private var hyperspacePlayer: AVAudioPlayerNode? = nil
    /// Pre-decoded PCM buffer for hyperspace.mp3 (decoded once at startup).
    private var hyperspaceBuffer: AVAudioPCMBuffer?  = nil

    /// Dedicated player for no_hyperspace.wav — played when the player presses
    /// Space during the post-jump cooldown period.  Re-pressing Space cancels
    /// any in-flight play and restarts from the beginning.
    private var noHyperspacePlayer: AVAudioPlayerNode? = nil
    /// Pre-decoded PCM buffer for no_hyperspace.wav (decoded once at startup).
    private var noHyperspaceBuffer: AVAudioPCMBuffer?  = nil

    // MARK: - Lifecycle

    /// Pre-build all PCM buffers, create one player per sound, and start the engine.
    /// Call once from the main thread at game startup (GameEngine.start()).
    func start() {
        buffers     = buildAllSoundBuffers()    // 441-sample fades — one-shot / sound board
        loopBuffers = buildSaucerLoopBuffers()  // 16-sample fades  — saucer .loops

        // Load thrust.wav from the app bundle.  Stored in buffers[] so directPlay /
        // directPlayTwice on the sound board work without special-casing.
        if let url  = Bundle.main.url(forResource: "thrust", withExtension: "wav"),
           let file = try? AVAudioFile(forReading: url),
           let buf  = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                       frameCapacity: AVAudioFrameCount(file.length)),
           (try? file.read(into: buf)) != nil {
            buffers[SoundID.thrust.rawValue] = buf
        } else {
            logger.log("SoundEngine: thrust.wav not found or unreadable", level: .info)
        }

        // Load hyperspace.mp3 into a dedicated player node.
        // AVAudioFile decodes the MP3 to PCM on read; processingFormat reflects the
        // decoded format (typically stereo 44.1 kHz) so the node is connected with
        // the correct channel count and sample rate.
        if let url  = Bundle.main.url(forResource: "hyperspace", withExtension: "mp3"),
           let file = try? AVAudioFile(forReading: url),
           let buf  = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                       frameCapacity: AVAudioFrameCount(file.length)),
           (try? file.read(into: buf)) != nil {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: file.processingFormat)
            node.volume = 0.85
            hyperspacePlayer = node
            hyperspaceBuffer = buf
            logger.log("SoundEngine: hyperspace.mp3 loaded (\(buf.frameLength) frames)", level: .info)
        } else {
            logger.log("SoundEngine: hyperspace.mp3 not found or unreadable", level: .info)
        }

        // Load no_hyperspace.wav into a dedicated player node.
        // Played (and restarted) whenever Space is pressed during the post-jump cooldown.
        if let url  = Bundle.main.url(forResource: "no_hyperspace", withExtension: "wav"),
           let file = try? AVAudioFile(forReading: url),
           let buf  = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                       frameCapacity: AVAudioFrameCount(file.length)),
           (try? file.read(into: buf)) != nil {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: file.processingFormat)
            node.volume = 0.80
            noHyperspacePlayer = node
            noHyperspaceBuffer = buf
            logger.log("SoundEngine: no_hyperspace.wav loaded (\(buf.frameLength) frames)", level: .info)
        } else {
            logger.log("SoundEngine: no_hyperspace.wav not found or unreadable", level: .info)
        }

        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate:   kSoundSampleRate,
            channels:     1,
            interleaved:  false
        ) else {
            logger.log("SoundEngine: could not create audio format", level: .info)
            return
        }

        // Create one player per SoundID, connect to the shared mixer, set volume.
        for id in SoundID.allCases {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            node.volume = volumes[id.rawValue] ?? 1.0
            players[id.rawValue] = node
        }

        do {
            try engine.start()
            // Start all nodes in "playing" state — they output silence until a
            // buffer is scheduled, and stay running between sounds with no restart.
            for (_, node) in players { node.play() }
            logger.log("SoundEngine started — polyphonic, \(players.count) channels",
                       level: .info)
        } catch {
            logger.log("SoundEngine failed to start: \(error)", level: .info)
        }
    }

    /// Stop all nodes and shut down the engine.
    /// Call from the main thread at game teardown (GameEngine.stop()).
    func stop() {
        saucerLoopID     = nil
        thrustShouldLoop = false   // prevents dangling callbacks from re-queuing
        for (_, node) in players { node.stop() }
        hyperspacePlayer?.stop()     // cancel any in-flight hyperspace playback
        noHyperspacePlayer?.stop()   // cancel any in-flight no-hyperspace feedback
        engine.stop()
        logger.log("SoundEngine stopped", level: .info)
    }

    // MARK: - Game-loop API

    /// Play `id` as a one-shot sound (bumps, shot, explosion, newShip).
    ///
    /// If the same sound is already in progress it is stopped immediately and
    /// restarted — matching the original single-channel preempt semantics for
    /// same-sound re-triggers, without blocking any other channel.
    ///
    /// DEPARTURE FROM Megaroids.c: in the original, `setasound` / `setbsound`
    /// blocked lower-priority sounds entirely.  Here every sound has its own
    /// channel and plays regardless of what else is active.
    func play(_ id: SoundID) {
        guard let node = players[id.rawValue],
              let buffer = buffers[id.rawValue] else { return }
        node.stop()                          // cancel in-progress play of this sound
        node.scheduleBuffer(buffer, completionHandler: nil)
        node.play()                          // restart node after stop()
    }

    /// Feed one more tile into the saucer's buffer queue.
    ///
    /// Called on the main thread: three times at loop start (pre-queue), then
    /// once per `.dataConsumed` completion callback thereafter.  The guard on
    /// `saucerLoopID` stops re-queuing the moment `stopSaucerLoop()` clears it.
    ///
    /// Why back-to-back scheduling instead of `.loops`:
    ///   AVAudioPlayerNode `.loops` routes the seam through the SRC pipeline as a
    ///   boundary condition, producing a faint click regardless of buffer content.
    ///   Consecutively scheduled identical buffers are concatenated sample-by-sample
    ///   inside AVAudioEngine's render thread — no SRC involvement, truly gapless.
    private func continueSaucerLoop(id: SoundID) {
        guard saucerLoopID == id,
              let node = players[id.rawValue],
              let buffer = loopBuffers[id.rawValue] else { return }
        node.scheduleBuffer(buffer, completionCallbackType: .dataConsumed) { [weak self] _ in
            // Callback fires on the audio render thread; hop to main before accessing
            // saucerLoopID or calling scheduleBuffer (which is main-actor-isolated).
            DispatchQueue.main.async { [weak self] in
                self?.continueSaucerLoop(id: id)
            }
        }
    }

    /// Begin looping a saucer drone on its dedicated node.
    ///
    /// Idempotent — safe to call every game tick while the alien is on screen.
    /// Pre-queues 3 copies of the ~185 ms tile (~555 ms of headroom), then the
    /// completion handler keeps the queue fed indefinitely.  No stop()+play()
    /// cycle on the node — it stays in "playing" state, so there is no click
    /// when the drone starts.
    ///
    /// DEPARTURE FROM Megaroids.c: the original saucer drone preempted every
    /// other sound.  Here the saucer loops on its own channel and does not block
    /// other sounds.
    func startSaucerLoop(_ id: SoundID) {
        guard id == .bigSaucer || id == .littleSaucer else { return }
        if saucerLoopID == id { return }        // already looping this saucer — fast no-op

        // Switch saucer types (big ↔ little): drain the old node's queue cleanly.
        if let old = saucerLoopID {
            saucerLoopID = nil              // stop continueSaucerLoop from re-feeding old node
            players[old.rawValue]?.stop()
            players[old.rawValue]?.play()   // restore "playing silence" mode
        }
        saucerLoopID = id

        // Pre-queue 3 tiles.  The node is already in "playing" state (placed there
        // by start() or stopSaucerLoop()), so scheduling appends to its buffer queue
        // with no stop/play cycle and no audible gap.
        for _ in 0 ..< 3 { continueSaucerLoop(id: id) }
    }

    /// Stop the active saucer loop.  Idempotent — safe to call every game tick
    /// when the alien is off screen; no-op if no saucer is looping.
    func stopSaucerLoop() {
        guard let id = saucerLoopID else { return }
        saucerLoopID = nil                      // guard: stops continueSaucerLoop callbacks
        guard let node = players[id.rawValue] else { return }
        node.stop()                             // cancels all queued tiles immediately
        node.play()                             // back to "playing silence" for next use
    }

    // MARK: - Thrust loop

    /// Feed one tile into the thrust node's buffer queue.
    ///
    /// Mirrors continueSaucerLoop(): depth counter tracks buffers in flight so
    /// startThrustLoop() can top the queue back up to 2 on a fresh key-tap while
    /// a previous tap is still draining.  All callbacks hop to main thread.
    private func enqueueThrustTile() {
        guard let node   = players[SoundID.thrust.rawValue],
              let buffer = buffers[SoundID.thrust.rawValue] else { return }
        thrustLoopDepth += 1
        node.scheduleBuffer(buffer, completionCallbackType: .dataConsumed) { [weak self] _ in
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.thrustLoopDepth -= 1
                if self.thrustShouldLoop { self.enqueueThrustTile() }
            }
        }
    }

    /// Begin (or continue) looping the thrust sound.
    ///
    /// Idempotent — safe to call every game tick while the thrust key is held.
    /// Pre-queues 2 tiles so a quick tap always produces at least one full loop
    /// of audible playback.  The node stays in "playing" state (started by
    /// start()), so there is no click when the sound begins.
    func startThrustLoop() {
        thrustShouldLoop = true
        while thrustLoopDepth < 2 { enqueueThrustTile() }
    }

    /// Stop the thrust loop after the current queued tiles drain.
    ///
    /// Idempotent.  Does NOT call node.stop() — playback finishes cleanly so
    /// the last loop is audible in full rather than being cut off mid-sample.
    func stopThrustLoop() {
        thrustShouldLoop = false
    }

    // MARK: - Hyperspace one-shot

    /// Play hyperspace.mp3 once and call `onFinished` on the main thread when the
    /// audio has been fully heard (`.dataPlayedBack` — actual hardware playback end,
    /// not just buffer handoff).  GameEngine uses this to gate ship reappearance.
    ///
    /// If the file failed to load at startup, `onFinished` is called immediately so
    /// the caller falls back gracefully (ship will reappear after the ceiling ticks).
    func playHyperspace(onFinished: @escaping () -> Void) {
        guard let node   = hyperspacePlayer,
              let buffer = hyperspaceBuffer else {
            // No audio available — release immediately so the ship isn't stuck.
            onFinished()
            return
        }
        node.stop()   // cancel any previous play (shouldn't happen with 15 s cooldown)
        node.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { _ in
            // Fires on the audio render thread — hop to main before touching game state.
            DispatchQueue.main.async { onFinished() }
        }
        node.play()
    }

    // MARK: - No-hyperspace feedback

    /// Play no_hyperspace.wav as a one-shot.  If the sound is currently playing
    /// it is stopped and restarted from the beginning — so repeated Space presses
    /// during the cooldown each produce a fresh play of the clip.
    func playNoHyperspace() {
        guard let node   = noHyperspacePlayer,
              let buffer = noHyperspaceBuffer else { return }
        node.stop()
        node.scheduleBuffer(buffer, completionHandler: nil)
        node.play()
    }

    // MARK: - Sound-board / debug API

    /// Play `id` once unconditionally on its channel.  Sound Debug panel use only.
    func directPlay(_ id: SoundID) {
        play(id)
    }

    /// Schedule `id` twice back-to-back on its channel to test loop continuity.
    /// Sound Debug panel use only.
    func directPlayTwice(_ id: SoundID) {
        guard let node = players[id.rawValue],
              let buffer = buffers[id.rawValue] else { return }
        node.stop()
        node.scheduleBuffer(buffer)
        node.scheduleBuffer(buffer, completionHandler: nil)
        node.play()
    }

    // MARK: - Thrust diagnostic (Sound Debug panel)

    /// Build a SoundDiagnostic for the thrust WAV so it appears on the sound board.
    /// Converts Float32 samples to the same signed-UInt8 sparkline format used by
    /// the PCM-generated sounds (128 = silence, matching Int8 bitPattern encoding).
    func thrustDiagnostic() -> SoundDiagnostic? {
        guard let buf         = buffers[SoundID.thrust.rawValue],
              let channelData = buf.floatChannelData else { return nil }
        let count    = Int(buf.frameLength)
        let ptr      = channelData[0]
        let sparkline: [UInt8] = (0 ..< min(200, count)).map { i in
            UInt8(bitPattern: Int8(clamping: Int((ptr[i] * 127).rounded())))
        }
        return SoundDiagnostic(
            name:       "thrust",
            soundID:    SoundID.thrust.rawValue,
            frameCount: count,
            durationMs: Double(count) / buf.format.sampleRate * 1000.0,
            rawMin:     sparkline.min() ?? 0,
            rawMax:     sparkline.max() ?? 0,
            sparkline:  sparkline
        )
    }
}

# Megaroids

A faithful macOS port of the 1984 Macintosh game **Megaroids** by Mike and Mitch Bunnell (Megamax Inc.).

---

## The Story

Forty years ago, a kid typed the source code to Megaroids by hand into a Megamax C compiler on an original Macintosh computer. That kid grew up, and the source code was long gone — until the internet proved it forgets nothing.

A PDF of *Programming C on the Macintosh* by Terry A. Ward (1986) turned up with what appeared to be the original source included. Separately, a build called **Megaroids ][**, described as a LightSpeed C translation of the original Megamax C program, surfaced and ran inside [Mini vMac](https://www.gryphel.com/c/minivmac/). Seeing it run again after forty years confirmed what the sprites were supposed to look like — and made it possible to extract several of them directly from the application binary, because OCR of hex data from a scanned book is exactly as reliable as it sounds, and the book itself had errors beyond the challenge of converting it to digital form.

All of it — sprite tables, sound data, physics constants, collision masks, everything — was assembled into a single master file, `Megaroids.c`, as the sole source of truth. From there, [Claude Code](https://claude.com/claude-code) was used to design an overall approach and then handle every line of Swift. This is only the author's second Claude Code project and the first translation of something this old. The approach was almost certainly not optimal. The result was nonetheless remarkable.

This is a *could it be done* project. No claim is made to any copyright. The game and everything it contains belongs entirely to Mike and Mitch Bunnell.

---

## What Was Built

A native **macOS 26+ SwiftUI app** that runs the original Megaroids game at pixel-accurate fidelity to the 1984 original, wrapped in a new arcade-style UI with modern high-score tracking.

The game logic runs at the original **512×342** resolution with **integer-scaled rendering** so it fills any window or full-screen display cleanly — 1×, 2×, 3×, and up. The 60 Hz game loop, physics constants, sprite data, explosion coordinates, PRNG, collision tables, and scoring rules are all taken verbatim from `Megaroids.c`.

Five small deviations from the original were made intentionally:

- **Polyphonic audio** — the original had one hardware channel; the port mixes all sounds simultaneously with no priority muting (see below).
- **Hyperspace audio timing** — the ship reappears when `hyperspace.mp3` finishes playing rather than after a fixed tick count, so the transit duration is exactly as long as the sound effect.
- **Hyperspace cooldown feedback** — pressing Space during the post-jump lockout plays a short `no_hyperspace.wav` clip so the player knows the attempt was registered but blocked. Re-pressing restarts the clip.
- **Hyperspace cooldown** — a lockout after each jump prevents hyperspace spam, which felt right for modern play.
- **Wave counter** — since high scores track wave *and* score, the HUD now shows the current wave number.

---

## Technical Highlights

### The Source of Truth Problem

The core challenge of this project was data fidelity, not code. `Megaroids.c` is a hand-assembled file combining OCR'd source (unreliable), manually corrected hex tables (error-prone), and sprite data extracted directly from the binary (more reliable but still requiring validation). A **debug sprite viewer** (Cmd+D) was built before any game logic — rendering every sprite and shadow mask at 3× scale — specifically to catch transcription errors visually. It caught several. The **sound debug panel** (Cmd+S) did the same for audio: sparklines, raw byte ranges, and a Play button per sound, so each waveform could be evaluated in isolation.

### 1-Bit Rendering via `UInt16` Back Buffer

The renderer maintains a `[UInt16]` back buffer of 32 words × 342 rows, mirroring the original Mac's framebuffer layout. Each tick: `clear()` fills it with `0xFFFF` (all white), the game objects write into it via bit-blit operations, then `commit()` converts it to a `CGImage` and hands it to SwiftUI's `Canvas`. Bit 1 = black on screen; bit 0 = white — the Mac's inverted convention, preserved exactly.

Sprites use the original **AND-mask technique**: the shadow mask is OR'd in first (filling the sprite interior white), then the sprite data is AND'd (stamping the black outline pixels). The bit-blit routines had to handle negative `x` coordinates correctly — asteroids enter from the left edge at `x = -40` — which required floor division via `x >> 4` and positive-modulo bit shift via `x & 15` rather than `/` and `%`, which truncate toward zero for negative values in Swift.

All 16 ship rotation frames are computed at startup from three base orientations in `SpriteData.swift` using the same anti-diagonal reflection as the original C: `(r, c) → (28-c, 28-r)`, operating in 29×29 pixel space with axis 28, exactly matching the M68K output.

### Fixed-Point Physics

Ship position and velocity use **fixed-point ×256 arithmetic**, matching the original C exactly. The `addx[]` table from `Megaroids.c` drives both thrust acceleration and shot spawn positions. A subtle friction bug — the original code could stall at sub-unit velocities — was fixed by ensuring a minimum 1-unit decay for small positive values, matching the behavior implied by the original rather than its literal code.

### The Audio Problem: One Channel vs. Seven

The original Mac 512K had a single hardware audio channel driven by a 60 Hz interrupt (`do_sound()`). A priority table (`setasound`/`setbsound`) meant only one sound played at a time — the saucer drone silenced shots, explosions, and the heartbeat entirely.

Reproducing that architecture on macOS produced an immediate problem: every sound switch required `player.stop()` + `player.play()`, and macOS's hardware I/O buffer is approximately 23 ms wide. The result was an audible click on every sound transition.

The solution was full polyphony: **eight `AVAudioPlayerNode` instances**, one per `SoundID`, all connected to a shared `AVAudioMixerNode` inside `AVAudioEngine`. All sounds mix simultaneously at hardware level with zero CPU cost. Per-sound volume constants replace the priority table. The saucer drones loop via `.loops` on their dedicated nodes — gapless, no seam artifact. Hyperspace transit uses a dedicated ninth node; an `AVAudioPlayerNode` completion callback fires when the audio has been fully heard, at which point the ship reappears — coupling the visual event precisely to the sound rather than a fixed tick count. A tenth node handles the cooldown-blocked feedback clip (`no_hyperspace.wav`), which stops and restarts on each fresh Space press so rapid attempts each produce a clean play of the sound.

The sound *data* itself came entirely from `Megaroids.c`: `pamp[]` amplitude envelopes and `pl[]` period tables, re-implemented in Swift to reproduce the M68K `open_sound()` / `do_sound()` algorithm tick-by-tick at 22050 Hz Float32. One notable subtlety: `Megaroids.c` initializes `int temp = 0` in `open_sound()`, but the original sounds were clearly audible square waves. With `temp = 0`, the math produces silence. The fix — initialize `temp = 1` — reproduces what the 68k C compiler almost certainly left in a non-zero register state through undefined behavior.

### The State Machine

`AppShell.swift` owns the top-level phase machine: attract cycle → game → high-score entry → back to attract. `GameEngine.swift` owns the inner game state (title / game / paused) and drives the 60 Hz `CADisplayLink`-style `Timer` in `.common` run-loop mode so it fires during window resize and menu interaction. All game logic and rendering runs on `@MainActor` — matching the original single-threaded Mac game and keeping SwiftUI safe without locks.

NSEvent key monitoring consumes game keys before they reach the responder chain, suppressing the system alert beep that would otherwise fire on Z, X, `/`, Space, and P.

### Scanline Wipe Transitions

The arcade UI wraps the game in an attract loop (title → high scores → how to play) with `ScanlineWipe` transitions — a custom SwiftUI animation that reveals or hides screens one scanline at a time, channeling the CRT aesthetic of the era.

High scores track both wave reached and score, sorted accordingly. The leaderboard holds 8 entries and persists via `UserDefaults`.

---

## Controls

| Action | Primary | Alternate |
|--------|---------|-----------|
| Rotate left | Z | ← Left Arrow · A |
| Rotate right | X | → Right Arrow · S |
| Thrust | / | ↑ Up Arrow · W |
| Fire (hold for auto-fire) | Shift | |
| Hyperspace | Space | |
| Pause | P | |
| Start game | 1 | |

The arrow-key and WASD bindings are undocumented in-game — a small easter egg for players who go looking.

---

## Building

Requires **Xcode 16+** and **macOS 26+**. No external dependencies.

1. Clone or download the repository.
3. **Create your own local `project.xcconfig`** (this keeps personal settings private and is git-ignored):
   - In the project root (same level as the `.xcodeproj`), create a new file named exactly `project.xcconfig`.
   - Add the following content:

```xcconfig
PRODUCT_BUNDLE_IDENTIFIER = com.yourname.megaroids     // Change to your own unique bundle ID
DEVELOPMENT_TEAM = ABCDE12345                          // Your 10-character Apple Team ID
```

3. Open `Megaroids.xcodeproj` in Xcode 26.4.1 or later and run.

Debug builds enable Cmd+D (sprite viewer) and Cmd+S (sound debug panel). The small saucer also spawns from wave 0 in debug builds for easier testing. Release builds strip both panels and restore the original `wave >= 3` spawn gate.

---

## Credits

**Original game:** Mike Bunnell & Mitch Bunnell, 1985, Megamax Inc.
**Source reference:** *Programming C on the Macintosh*, Terry A. Ward, 1986.
**Modern port:** Claude Code (Anthropic) — every line of Swift.
**Instigator:** Someone who remembered typing in that source code forty years ago.

All rights to the original game remain with the Bunnell family.
import SwiftUI
import AppKit
import CoreText

@Observable
@MainActor
final class AppState {
    var showSpriteDebug = false
    var showSoundDebug  = false
    /// Set by "Scores > Clear High Scores…"; consumed by AppShellView alert.
    var clearHighScoresRequested = false
}

@main
struct MegaroidsApp: App {
    private var appState = AppState()

    init() {
        // Expand the 3 base ship rotations into all 16 at launch,
        // before any view (game or debug) tries to use the ship arrays.
        SpriteFactory.expandShips()
        
        Self.registerVCRFont()
    }

    private static func registerVCRFont() {
        guard let url = Bundle.main.url(forResource: "VCR OSD Mono", withExtension: "ttf") else {
            fatalError("VCR OSD Mono.ttf missing from bundle — add it to Copy Bundle Resources")
        }
        var cfError: Unmanaged<CFError>?
        let ok = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &cfError)
        guard ok else {
            let desc = cfError?.takeUnretainedValue().localizedDescription ?? "unknown error"
            fatalError("VCR OSD Mono registration failed: \(desc)")
        }
        assert(NSFont(name: "VCROSDMono", size: 12) != nil,
               "Font registered but PostScript name 'VCROSDMono' not found — check the TTF")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
        }
        // Allow the window to grow above its minimum content size — required for
        // macOS to expose "Enter Full Screen" in the View menu and support the
        // standard Cmd+Ctrl+F shortcut.  The renderer's updateScale(for:) adapts
        // to any window size via integer scaling.
        .windowResizability(.contentMinSize)
        .commands {
            // Remove SwiftUI's automatic "File > New Window" — only one game window allowed.
            CommandGroup(replacing: .newItem) { }

            CommandMenu("Scores") {
                Button("Clear High Scores…") {
                    appState.clearHighScoresRequested = true
                }
            }
            // Debug tools (Sprite Viewer, Sound Test) are accessible via Cmd+D / Cmd+S
            // through the key monitor — no menu items, hidden in debug, absent in release.
        }
    }
}

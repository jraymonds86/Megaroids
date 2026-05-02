import SwiftUI
import AppKit

// MARK: - ContentView

struct ContentView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        if appState.showSpriteDebug {
            SpriteDebugView()
                .frame(minWidth: 800, minHeight: 600)
                .background(DebugKeyMonitor(appState: appState))
        } else if appState.showSoundDebug {
            SoundDebugView()
                .frame(minWidth: 640, minHeight: 520)
                .background(DebugKeyMonitor(appState: appState))
        } else {
            AppShellView()
                .background(WindowConfigurator())
        }
    }
}

// Reaches up to the hosting NSWindow once it is in the hierarchy and:
//   • enables full-screen (collection behavior)
//   • restores saved window size (defaults to 2× on first launch)
//   • restores full-screen state from last session
//   • persists size changes and full-screen transitions to UserDefaults
private struct WindowConfigurator: NSViewRepresentable {

    private static let keySize       = "megaroids.windowSize"
    private static let keyFullScreen = "megaroids.isFullScreen"

    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async {
            guard let window = v.window else { return }

            window.collectionBehavior.formUnion([.fullScreenPrimary, .fullScreenAllowsTiling])

            // Restore or default window size (skip while going straight to full screen).
            let defaults = UserDefaults.standard
            let savedSize = defaults.array(forKey: Self.keySize) as? [Double]
            if let s = savedSize {
                let w = max(CGFloat(LOGICAL_WIDTH),  CGFloat(s[0]))
                let h = max(CGFloat(LOGICAL_HEIGHT), CGFloat(s[1]))
                window.setContentSize(CGSize(width: w, height: h))
            } else {
                // First launch — default to 2×.
                window.setContentSize(CGSize(width: LOGICAL_WIDTH  * 2,
                                             height: LOGICAL_HEIGHT * 2))
                window.center()
            }

            // Re-enter full screen if that was the last state (brief delay lets the
            // window finish its initial layout before the animation begins).
            if defaults.bool(forKey: Self.keyFullScreen) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    window.toggleFullScreen(nil)
                }
            }

            // Persist full-screen transitions.
            NotificationCenter.default.addObserver(
                context.coordinator,
                selector: #selector(Coordinator.didEnterFullScreen),
                name: NSWindow.didEnterFullScreenNotification, object: window)
            NotificationCenter.default.addObserver(
                context.coordinator,
                selector: #selector(Coordinator.didExitFullScreen),
                name: NSWindow.didExitFullScreenNotification, object: window)

            // Persist window size after a user drag (not during live resize — too frequent).
            NotificationCenter.default.addObserver(
                context.coordinator,
                selector: #selector(Coordinator.didEndLiveResize),
                name: NSWindow.didEndLiveResizeNotification, object: window)
        }
        return v
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class Coordinator: NSObject {
        @objc func didEnterFullScreen(_ n: Notification) {
            UserDefaults.standard.set(true, forKey: keyFullScreen)
        }
        @objc func didExitFullScreen(_ n: Notification) {
            UserDefaults.standard.set(false, forKey: keyFullScreen)
        }
        @objc func didEndLiveResize(_ n: Notification) {
            guard let window = n.object as? NSWindow,
                  !window.styleMask.contains(.fullScreen),
                  let size = window.contentView?.bounds.size else { return }
            UserDefaults.standard.set([Double(size.width), Double(size.height)],
                                      forKey: keySize)
        }
    }
}

// Installed while a debug view is visible (AppShell's key monitor is not running then).
// Cmd+D and Cmd+S toggle between debug views or dismiss back to the game, mirroring
// the behavior of AppShell's key monitor when the game is in the foreground.
private struct DebugKeyMonitor: NSViewRepresentable {
    let appState: AppState

    func makeNSView(context: Context) -> NSView {
        context.coordinator.install(appState: appState)
        return NSView()
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class Coordinator {
        private var monitor: Any?

        func install(appState: AppState) {
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [appState] event in
                guard event.modifierFlags.contains(.command) else { return event }
                switch event.keyCode {
                case 2: // Cmd+D — toggle sprite debug; close sound debug if opening
                    MainActor.assumeIsolated {
                        appState.showSpriteDebug.toggle()
                        if appState.showSpriteDebug { appState.showSoundDebug = false }
                    }
                    return nil
                case 1: // Cmd+S — toggle sound debug; close sprite debug if opening
                    MainActor.assumeIsolated {
                        appState.showSoundDebug.toggle()
                        if appState.showSoundDebug { appState.showSpriteDebug = false }
                    }
                    return nil
                default:
                    return event
                }
            }
        }

        deinit { if let m = monitor { NSEvent.removeMonitor(m) } }
    }
}

#Preview {
    ContentView()
        .environment(AppState())
}

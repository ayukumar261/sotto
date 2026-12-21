// Apple
import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Shows Sotto in the Dock at launch.
    func applicationDidFinishLaunching(_: Notification) {
        NSApp.setActivationPolicy(.regular)
    }
}

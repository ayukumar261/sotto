// Apple
import AppKit
import SwiftUI

@MainActor
final class SettingsWindow {
    private let settings: SettingsStore
    private let permissions: Permissions
    private let login: Login
    private var window: NSWindow?

    /// Prepares the Settings window without opening it, creating it on first use and reusing it after that.
    ///
    /// - Parameters:
    ///   - settings: the settings the window edits
    ///   - permissions: the permissions the window shows and requests
    ///   - login: whether Sotto opens at login
    init(settings: SettingsStore, permissions: Permissions, login: Login) {
        self.settings = settings
        self.permissions = permissions
        self.login = login
    }

    /// Brings Sotto forward and shows the window.
    func show() {
        // Catch up with any change made in System Settings while the window was closed
        login.refresh()

        let window = self.window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)

        // Follow permission changes until the window closes
        permissions.startMonitoring { [weak window] in window?.isVisible == true }
    }

    /// Saves the settings, closes the window, and returns focus to the previous app.
    private func save() {
        settings.save()
        window?.orderOut(nil)
        NSApp.hide(nil)
    }

    /// Creates the Settings window around `SettingsView`.
    ///
    /// - Returns: the window, centred and not yet on screen
    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: SettingsView.size),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Sotto"
        window.titlebarAppearsTransparent = true
        window.backgroundColor = SettingsView.titleBar
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: SettingsView(
                settings: settings,
                permissions: permissions,
                login: login,
                onSave: { [weak self] in self?.save() }
            )
        )
        window.center()
        return window
    }
}

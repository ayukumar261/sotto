// Apple
import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore()
    private let login = Login()
    private let keyboard = Keyboard()
    private var permissions: Permissions?
    private var settingsWindow: SettingsWindow?

    /// Builds Sotto's parts at launch and connects them.
    func applicationDidFinishLaunching(_: Notification) {
        // Appear in the Dock, with a main menu for standard shortcuts
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = MainMenu.make(onSettings: { [weak self] in self?.showSettings() })

        // Create the parts
        let permissions = Permissions(keyboard: keyboard)
        let settingsWindow = SettingsWindow(
            settings: settings,
            permissions: permissions,
            login: login
        )

        self.permissions = permissions
        self.settingsWindow = settingsWindow

        // Open at login from now on, unless the user has turned that off
        login.applyDefault()

        // Ask for anything still missing before the first dictation
        if !settings.hasDeepgramKey || !permissions.allGranted { showSettings() }
    }

    /// Opens Settings when the user clicks the Dock icon or opens Sotto again.
    ///
    /// - Returns: true, always
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        showSettings()
        return true
    }

    /// Stops the permission checks before the app quits.
    func applicationWillTerminate(_: Notification) {
        permissions?.stopMonitoring()
    }

    /// Shows the Settings window.
    private func showSettings() {
        settingsWindow?.show()
    }
}

// Apple
import AppKit

// Internal
import SottoCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore()
    private let login = Login()
    private let keyboard = Keyboard()
    private let overlay = Overlay()
    private var permissions: Permissions?
    private var dictation: Dictation?
    private var settingsWindow: SettingsWindow?

    /// Builds Sotto's parts at launch and connects them, without holding any dictation logic itself.
    func applicationDidFinishLaunching(_: Notification) {
        // Appear in the Dock, with a main menu for standard shortcuts
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = MainMenu.make(onSettings: { [weak self] in self?.showSettings() })

        // Create the parts
        let permissions = Permissions(keyboard: keyboard)
        let dictation = Dictation(
            settings: settings,
            permissions: permissions,
            transcriber: Deepgram(),
            cleaner: Anthropic(),
            overlay: overlay
        )
        let settingsWindow = SettingsWindow(
            settings: settings,
            permissions: permissions,
            login: login
        )

        // Route events between them
        keyboard.onTap = { [weak dictation] in dictation?.toggle() }
        keyboard.onEscape = { [weak dictation] in dictation?.cancel() }
        dictation.onNeedsSettings = { [weak self] in self?.showSettings() }

        self.permissions = permissions
        self.dictation = dictation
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

    /// Stops any dictation and the permission checks before the app quits.
    func applicationWillTerminate(_: Notification) {
        dictation?.shutdown()
        permissions?.stopMonitoring()
    }

    /// Shows the Settings window.
    private func showSettings() {
        settingsWindow?.show()
    }
}

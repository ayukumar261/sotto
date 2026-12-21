// Apple
import ServiceManagement
import SwiftUI
import os

@MainActor
final class Login: ObservableObject {
    // Constants
    private static let choiceKey = "openAtLogin"
    private static let logger = Logger(subsystem: "sotto", category: "Login")

    @Published private(set) var isEnabled = false
    @Published private(set) var needsApproval = false

    private let service = SMAppService.mainApp
    private let defaults: UserDefaults

    /// Reads whether Sotto is registered to open when the user logs in.
    ///
    /// macOS keeps the registration in System Settings › General › Login Items, where the user can also change
    /// it. While macOS is waiting for the user to allow Sotto there, `needsApproval` is true.
    ///
    /// - Parameters:
    ///   - defaults: where the user's choice is remembered
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        refresh()
    }

    /// Turns opening at login on the first time Sotto runs, and never overrides the user's choice after that.
    func applyDefault() {
        guard defaults.object(forKey: Self.choiceKey) == nil else { return }
        setEnabled(true)
    }

    /// Turns opening at login on or off, and remembers the choice.
    ///
    /// A failure is logged rather than shown, and the switch simply stays as macOS reports it.
    ///
    /// - Parameters:
    ///   - enabled: whether Sotto should open at login
    func setEnabled(_ enabled: Bool) {
        defaults.set(enabled, forKey: Self.choiceKey)
        do {
            // Change the registration only when it differs, since macOS rejects repeats
            switch (enabled, service.status) {
            case (true, .notRegistered), (true, .notFound):
                try service.register()
            case (false, .enabled), (false, .requiresApproval):
                try service.unregister()
            default:
                break
            }
            Self.logger.notice("Open at login turned \(enabled ? "on" : "off", privacy: .public)")
        } catch {
            Self.logger.error("Could not change open at login: \(error.localizedDescription, privacy: .public)")
        }
        refresh()
    }

    /// Re-reads the registration, which the user may have changed in System Settings.
    func refresh() {
        let status = service.status
        if isEnabled != (status == .enabled) { isEnabled = status == .enabled }
        if needsApproval != (status == .requiresApproval) { needsApproval = status == .requiresApproval }
    }

    /// Opens Login Items in System Settings, where the user can allow Sotto.
    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

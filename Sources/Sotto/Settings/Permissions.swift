// Apple
import AVFoundation
import AppKit
import SwiftUI

@MainActor
final class Permissions: ObservableObject {
    // Constants
    private static let refreshInterval: TimeInterval = 2

    enum Pane: String {
        case microphone = "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
        case accessibility = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        case keyboard = "x-apple.systempreferences:com.apple.Keyboard-Settings.extension"
    }

    @Published private(set) var microphone = false
    @Published private(set) var accessibility = false
    @Published private(set) var fnKey = false

    private let keyboard: Keyboard
    private var timer: Timer?

    /// Reads what macOS currently allows Sotto to do.
    ///
    /// Microphone access lets Sotto record. Accessibility lets it watch the keyboard and press Command-V. The Fn
    /// key counts as allowed once its monitor is running, which happens as soon as Accessibility is granted.
    ///
    /// - Parameters:
    ///   - keyboard: the monitor to start as soon as Accessibility is allowed
    init(keyboard: Keyboard) {
        self.keyboard = keyboard
        refresh()
    }

    /// Checks whether everything a dictation needs is allowed.
    ///
    /// - Returns: true when both the microphone and Accessibility are granted
    var allGranted: Bool {
        microphone && accessibility
    }

    /// Re-reads the permissions every two seconds for as long as they are being shown.
    ///
    /// macOS sends no notification when a permission changes, so the Settings window has to ask. The checks
    /// stop by themselves once the window is closed.
    ///
    /// - Parameters:
    ///   - isShown: reports whether the permissions are still on screen
    func startMonitoring(while isShown: @escaping () -> Bool) {
        refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: Self.refreshInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                if isShown() { self?.refresh() } else { self?.stopMonitoring() }
            }
        }
    }

    /// Stops the periodic checks.
    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    /// Reads the permissions now, starting the Fn key monitor once Accessibility is allowed.
    func refresh() {
        update(\.microphone, to: AVCaptureDevice.authorizationStatus(for: .audio) == .authorized)
        update(\.accessibility, to: AXIsProcessTrusted())
        update(\.fnKey, to: accessibility && keyboard.start())
    }

    /// Asks for microphone access, or opens System Settings if the user already declined.
    func requestMicrophone() {
        if AVCaptureDevice.authorizationStatus(for: .audio) == .denied {
            open(.microphone)
        } else {
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }
        }
    }

    /// Shows macOS's Accessibility prompt and opens the matching System Settings pane.
    func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        open(.accessibility)
    }

    /// Opens one of the panes of System Settings that Sotto sends the user to.
    ///
    /// The microphone and accessibility panes are under Privacy & Security. The keyboard pane is where "Press 🌐
    /// key to" is set.
    ///
    /// - Parameters:
    ///   - pane: the pane to open
    func open(_ pane: Pane) {
        if let url = URL(string: pane.rawValue) { NSWorkspace.shared.open(url) }
    }

    /// Assigns a value only when it changed, so the Settings window redraws only on real changes.
    ///
    /// - Parameters:
    ///   - keyPath: the permission to update
    ///   - value: whether macOS allows it now
    private func update(_ keyPath: ReferenceWritableKeyPath<Permissions, Bool>, to value: Bool) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }
}

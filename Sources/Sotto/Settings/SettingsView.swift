// Apple
import AppKit
import SwiftUI

struct SettingsView: View {
    // Constants
    static let size = NSSize(width: 480, height: 490)
    static let background = NSColor(name: nil) { appearance in
        // Use a plain gray, because the system background picks up a tint from the wallpaper in dark mode
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(white: 0.13, alpha: 1)
            : NSColor(white: 0.93, alpha: 1)
    }
    static let titleBar = NSColor(name: nil) { appearance in
        // Shade the title bar a little lighter than the content, so the two read as separate areas
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(white: 0.18, alpha: 1)
            : NSColor(white: 0.98, alpha: 1)
    }

    @ObservedObject var settings: SettingsStore
    @ObservedObject var permissions: Permissions
    @ObservedObject var login: Login
    let onSave: () -> Void

    /// Lays out the Settings window's content.
    ///
    /// It shows the API keys, opening at login, and the permissions Sotto needs. Save, which stores the settings
    /// and closes the window, sits at the bottom.
    ///
    /// - Returns: the form and the button, at the window's fixed size
    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("API Keys") {
                    LabeledContent("Deepgram") {
                        SecureField("Deepgram", text: $settings.deepgramKey, prompt: Text("Paste your Deepgram key"))
                            .labelsHidden()
                    }
                    LabeledContent("Anthropic") {
                        SecureField(
                            "Anthropic",
                            text: $settings.anthropicKey,
                            prompt: Text("Paste your Anthropic key")
                        )
                        .labelsHidden()
                    }
                }

                Section("Startup") {
                    if login.needsApproval {
                        row("Open at login", detail: "Allow Sotto in Login Items") {
                            Button("Open", action: login.openSystemSettings)
                        }
                    } else {
                        row("Open at login", detail: "Start Sotto when you log in") {
                            Toggle("Open at login", isOn: openAtLogin)
                                .labelsHidden()
                                .toggleStyle(.switch)
                        }
                    }
                }

                Section("Permissions") {
                    permission(
                        "Microphone",
                        allowed: permissions.microphone,
                        request: permissions.requestMicrophone
                    )
                    permission(
                        "Accessibility",
                        allowed: permissions.accessibility && permissions.fnKey,
                        request: permissions.requestAccessibility
                    )
                    row("Fn key", detail: "Set “Press \(Image(systemName: "globe")) key to” to “Do Nothing”") {
                        Button("Open") { permissions.open(.keyboard) }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .scrollDisabled(true)

            Divider()

            HStack(spacing: 8) {
                Text("Tap Fn to dictate. Tap again to paste.")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Save", action: onSave)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!settings.hasDeepgramKey)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Color(nsColor: Self.background))
    }

    /// Connects the Open at login switch, which registers with macOS as soon as it's flipped.
    ///
    /// - Returns: a binding that reads and changes the login item
    private var openAtLogin: Binding<Bool> {
        Binding(get: { login.isEnabled }, set: { login.setEnabled($0) })
    }

    /// Lays out a row with its control centred vertically, like System Settings.
    ///
    /// - Parameters:
    ///   - title: the row's name
    ///   - detail: a short explanation under the name, which may hold an image, or nil for none
    ///   - control: builds the control on the right
    /// - Returns: the row
    private func row<Control: View>(
        _ title: String,
        detail: LocalizedStringKey? = nil,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            control()
        }
        .accessibilityElement(children: .contain)
    }

    /// Lays out a permission row, with a green "Allowed" once granted and an Allow button until then.
    ///
    /// - Parameters:
    ///   - title: the permission's name
    ///   - allowed: whether it is granted
    ///   - request: asks for the permission
    /// - Returns: the row
    private func permission(
        _ title: String,
        allowed: Bool,
        request: @escaping () -> Void
    ) -> some View {
        row(title) {
            if allowed {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    Text("Allowed").foregroundStyle(.secondary)
                }
            } else {
                Button("Allow", action: request)
            }
        }
    }
}

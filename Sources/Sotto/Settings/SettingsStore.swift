// Apple
import Foundation
import Security
import SwiftUI
import os

@MainActor
final class SettingsStore: ObservableObject {
    // Constants
    private static let item: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "sotto",
        kSecAttrAccount: "keys",
    ]
    private static let logger = Logger(subsystem: "sotto", category: "SettingsStore")

    private struct Keys: Codable {
        var deepgram = ""
        var anthropic = ""
    }

    @Published var deepgramKey: String
    @Published var anthropicKey: String

    /// Loads the saved API keys from the Keychain, defaulting to none.
    ///
    /// The Settings window edits these values directly, so the next dictation uses them right away, but they are
    /// stored only by `save()`. Until then a key may still have whitespace around it.
    convenience init() {
        let keys = Self.load()
        self.init(deepgramKey: keys.deepgram, anthropicKey: keys.anthropic)
    }

    /// Holds the given API keys without reading the Keychain, storing them only if `save()` is called.
    ///
    /// - Parameters:
    ///   - deepgramKey: the key for transcription, or an empty string for none
    ///   - anthropicKey: the key for cleanup, or an empty string for none
    init(deepgramKey: String, anthropicKey: String) {
        self.deepgramKey = deepgramKey
        self.anthropicKey = anthropicKey
    }

    /// Checks whether a Deepgram key has been entered.
    ///
    /// - Returns: true when the key isn't empty
    var hasDeepgramKey: Bool {
        !deepgramKey.isEmpty
    }

    /// Checks whether an Anthropic key has been entered, which is what sends each dictation to Claude.
    ///
    /// - Returns: true when the key isn't empty
    var hasAnthropicKey: Bool {
        !anthropicKey.isEmpty
    }

    /// Trims the keys and stores them together in one item in the login Keychain.
    ///
    /// The item is replaced, not updated, so that it always belongs to the build that saved it.
    func save() {
        deepgramKey = deepgramKey.trimmingCharacters(in: .whitespacesAndNewlines)
        anthropicKey = anthropicKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = try? JSONEncoder().encode(Keys(deepgram: deepgramKey, anthropic: anthropicKey)) else { return }

        // Replace the item, logging the status code of a failure but never the keys
        SecItemDelete(Self.item as CFDictionary)
        var query = Self.item
        query[kSecValueData] = data
        let status = SecItemAdd(query as CFDictionary, nil)
        if status != errSecSuccess { Self.logger.error("Could not save the keys: \(status, privacy: .public)") }
    }

    /// Reads the keys from Sotto's item in the login Keychain.
    ///
    /// macOS ties the item to the build that saved it. After a rebuild it asks for the login password before
    /// the first read, which waits here until the user answers.
    ///
    /// - Returns: the saved keys, or empty keys when there is no item or macOS refuses to give it
    private static func load() -> Keys {
        var query = item
        query[kSecReturnData] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data,
            let keys = try? JSONDecoder().decode(Keys.self, from: data)
        else {
            // Log why the keys are missing, unless nothing has been saved yet
            if status != errSecItemNotFound {
                logger.error("Could not read the keys: \(status, privacy: .public)")
            }
            return Keys()
        }
        return keys
    }
}

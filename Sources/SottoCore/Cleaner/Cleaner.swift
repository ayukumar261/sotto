// Apple
import Foundation

public protocol Cleaner {
    func clean(_ transcript: String, context: Context, apiKey: String) async throws -> String
}

public struct Context: Equatable, Sendable {
    // Constants
    public static let maxTextBefore = 3000
    public static let maxTextAfter = 1000
    static let maxName = 200
    public static let empty = Context()

    public let appName: String?
    public let windowTitle: String?
    public let textBefore: String
    public let textAfter: String

    /// Creates a record of what surrounded the cursor, keeping only the text nearest to it.
    ///
    /// Sotto reads these values through Accessibility from the input it will paste into, and many apps expose
    /// only some of them. Blank names become nil. Text beyond the limits, which are counted in characters, is
    /// dropped from the far end, so each request stays small and fast.
    ///
    /// - Parameters:
    ///   - appName: the app's name, such as "Notes"
    ///   - windowTitle: the window's title, which often names the document
    ///   - textBefore: the text before the cursor, or before the selection the paste will replace
    ///   - textAfter: the text after the cursor, or after the selection the paste will replace
    public init(appName: String? = nil, windowTitle: String? = nil, textBefore: String = "", textAfter: String = "") {
        self.appName = Self.name(appName)
        self.windowTitle = Self.name(windowTitle)
        self.textBefore = String(textBefore.suffix(Self.maxTextBefore))
        self.textAfter = String(textAfter.prefix(Self.maxTextAfter))
    }

    /// Trims a name, shortens it to `maxName` characters, and drops it if blank.
    ///
    /// - Parameters:
    ///   - value: the name as the app reported it
    /// - Returns: the tidied name, or nil when it is missing or blank
    private static func name(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : String(trimmed.prefix(maxName))
    }
}

// Apple
import Foundation

public enum CleanerError: LocalizedError, Equatable {
    case missingKey
    case invalidResponse
    case unusableReply
    case service(status: Int)
    case offline
    case timedOut
    case network(code: Int)

    /// Sorts a network error into being offline, a timeout, or anything else.
    ///
    /// - Parameters:
    ///   - error: the error the request threw
    public init(_ error: URLError) {
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed: self = .offline
        case .timedOut: self = .timedOut
        default: self = .network(code: error.errorCode)
        }
    }

    /// Explains to the user why a transcript could not be cleaned, which fails the dictation.
    ///
    /// The pill shows this text. Every Anthropic problem gets the same short message, and the case itself, with
    /// its HTTP status or network error code, goes to the log for debugging. Being offline and a timeout get their
    /// own messages.
    ///
    /// - Returns: a short sentence for the pill
    public var errorDescription: String? {
        switch self {
        case .offline: return "No internet connection."
        case .timedOut: return "Anthropic timed out."
        default: return "Anthropic failed."
        }
    }
}

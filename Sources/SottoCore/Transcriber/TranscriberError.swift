// Apple
import Foundation

public enum TranscriberError: LocalizedError, Equatable {
    case missingKey
    case invalidResponse
    case noSpeech
    case service(status: Int)
    case offline
    case timedOut
    case network(code: Int)

    /// Sorts a network error into being offline, a timeout, or anything else.
    ///
    /// - Parameters:
    ///   - error: the error the upload threw
    public init(_ error: URLError) {
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed: self = .offline
        case .timedOut: self = .timedOut
        default: self = .network(code: error.errorCode)
        }
    }

    /// Explains to the user why a recording could not become text.
    ///
    /// The pill shows this text. Every Deepgram problem gets the same short message, and the case itself, with
    /// its HTTP status or network error code, goes to the log for debugging. Silence, being offline, and a
    /// timeout get their own messages.
    ///
    /// - Returns: a short sentence for the pill
    public var errorDescription: String? {
        switch self {
        case .noSpeech: return "No speech detected."
        case .offline: return "No internet connection."
        case .timedOut: return "Deepgram timed out."
        default: return "Deepgram failed."
        }
    }
}

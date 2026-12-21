// Apple
import Foundation

enum RecorderError: LocalizedError, Equatable {
    case couldNotStart

    /// Explains to the user why recording could not start, which fails the dictation.
    ///
    /// The pill shows this text. The microphone can refuse to start when, for example, another app holds it
    /// exclusively.
    ///
    /// - Returns: a short sentence for the pill
    var errorDescription: String? {
        switch self {
        case .couldNotStart: return "Microphone failed."
        }
    }
}

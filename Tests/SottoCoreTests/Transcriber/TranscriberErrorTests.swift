// Apple
import Foundation

// Internal
@testable import SottoCore

// Testing
import Testing

@Suite("TranscriberError")
struct TranscriberErrorTests {
    @Test(
        "Says only that Deepgram failed, unless there was no speech",
        arguments: [
            (TranscriberError.missingKey, "Deepgram failed."),
            (.invalidResponse, "Deepgram failed."),
            (.service(status: 402), "Deepgram failed."),
            (.network(code: -1004), "Deepgram failed."),
            (.noSpeech, "No speech detected."),
            (.offline, "No internet connection."),
            (.timedOut, "Deepgram timed out."),
        ]
    )
    func descriptions(error: TranscriberError, description: String) {
        #expect(error.localizedDescription == description)
    }

    @Test(
        "Sorts network errors into offline, timed out, or other",
        arguments: [
            (URLError.Code.notConnectedToInternet, TranscriberError.offline),
            (.networkConnectionLost, .offline),
            (.timedOut, .timedOut),
            (.cannotConnectToHost, .network(code: URLError.Code.cannotConnectToHost.rawValue)),
        ]
    )
    func network(code: URLError.Code, expected: TranscriberError) {
        #expect(TranscriberError(URLError(code)) == expected)
    }
}

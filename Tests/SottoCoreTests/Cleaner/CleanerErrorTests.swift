// Apple
import Foundation

// Internal
@testable import SottoCore

// Testing
import Testing

@Suite("CleanerError")
struct CleanerErrorTests {
    @Test(
        "Says only that Anthropic failed, unless it was offline or timed out",
        arguments: [
            (CleanerError.missingKey, "Anthropic failed."),
            (.invalidResponse, "Anthropic failed."),
            (.unusableReply, "Anthropic failed."),
            (.service(status: 401), "Anthropic failed."),
            (.network(code: -1004), "Anthropic failed."),
            (.offline, "No internet connection."),
            (.timedOut, "Anthropic timed out."),
        ]
    )
    func descriptions(error: CleanerError, description: String) {
        #expect(error.localizedDescription == description)
    }

    @Test(
        "Sorts network errors into offline, timed out, or other",
        arguments: [
            (URLError.Code.notConnectedToInternet, CleanerError.offline),
            (.dataNotAllowed, .offline),
            (.timedOut, .timedOut),
            (.cannotFindHost, .network(code: URLError.Code.cannotFindHost.rawValue)),
        ]
    )
    func network(code: URLError.Code, expected: CleanerError) {
        #expect(CleanerError(URLError(code)) == expected)
    }
}

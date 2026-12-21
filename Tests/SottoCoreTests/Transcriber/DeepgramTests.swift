// Apple
import Foundation

// Internal
@testable import SottoCore

// Testing
import Testing

extension NetworkTests {
    @Suite("Deepgram")
    struct DeepgramTests {
        @Test("Takes the trimmed transcript of the best alternative")
        func transcript() throws {
            let body = response(#"{"transcript":" Hello, world. "}"#)
            #expect(try Deepgram.transcript(from: body) == "Hello, world.")
        }

        @Test("Treats a blank transcript as no speech, so nothing is pasted")
        func silence() {
            let body = response(#"{"transcript":" "}"#)
            #expect(throws: TranscriberError.noSpeech) {
                try Deepgram.transcript(from: body)
            }
        }

        @Test("Rejects bodies without a transcript", arguments: ["{}", "not json", #"{"results":{"channels":[]}}"#])
        func malformed(body: String) {
            #expect(throws: TranscriberError.invalidResponse) {
                try Deepgram.transcript(from: Data(body.utf8))
            }
        }

        @Test("Asks for the words as spoken, with fillers and no smart formatting")
        func options() {
            let query = query(Deepgram.request(apiKey: "key"))
            #expect(query["punctuate"] == "true")
            #expect(query["filler_words"] == "true")
            #expect(query["smart_format"] == nil)
        }

        @Test("Uploads the recording once to Nova-3 with the trimmed key")
        func upload() async throws {
            let session = Stub.session { _ in (200, response(#"{"transcript":"Hello."}"#)) }
            defer { session.invalidateAndCancel() }

            let text = try await Deepgram(session: session)
                .transcribe(audio: Data([0, 1]), apiKey: " test-key\n")

            #expect(text == "Hello.")
            let request = try #require(Stub.requests.first)
            #expect(Stub.requests.count == 1)
            #expect(request.httpMethod == "POST")
            #expect(request.url?.host == "api.deepgram.com")
            #expect(request.url?.path == "/v1/listen")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Token test-key")
            #expect(request.value(forHTTPHeaderField: "Content-Type") == "audio/wav")
            #expect(query(request)["model"] == "nova-3")
            #expect(query(request)["language"] == "en")
        }

        @Test("Reports a rejected key and does not retry")
        func rejectedKey() async {
            let session = Stub.session { _ in (401, Data()) }
            defer { session.invalidateAndCancel() }

            await #expect(throws: TranscriberError.service(status: 401)) {
                try await Deepgram(session: session).transcribe(audio: Data([0]), apiKey: "invalid")
            }
            #expect(Stub.requests.count == 1)
        }

        @Test("Never contacts Deepgram without a key")
        func missingKey() async {
            let session = Stub.session { _ in (200, Data()) }
            defer { session.invalidateAndCancel() }

            await #expect(throws: TranscriberError.missingKey) {
                try await Deepgram(session: session).transcribe(audio: Data(), apiKey: "\n ")
            }
            #expect(Stub.requests.isEmpty)
        }

        /// Wraps one alternative's JSON in a complete `/v1/listen` response.
        ///
        /// - Parameters:
        ///   - alternative: one candidate transcript, as JSON
        /// - Returns: the response body
        private func response(_ alternative: String) -> Data {
            Data(#"{"results":{"channels":[{"alternatives":[\#(alternative)]}]}}"#.utf8)
        }

        /// Reads a request's query parameters.
        ///
        /// - Parameters:
        ///   - request: the request the client built or sent
        /// - Returns: each parameter's value by name
        private func query(_ request: URLRequest) -> [String: String] {
            let items = request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems } ?? []
            return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { first, _ in first })
        }
    }
}

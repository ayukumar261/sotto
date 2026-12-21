// Apple
import Foundation

public struct Deepgram: Transcriber {
    // Constants
    private static let endpoint = URL(string: "https://api.deepgram.com/v1/listen")!
    private static let timeout: TimeInterval = 90

    struct Response: Decodable {
        let results: Results

        struct Results: Decodable {
            let channels: [Channel]
        }

        struct Channel: Decodable {
            let alternatives: [Alternative]
        }

        struct Alternative: Decodable {
            let transcript: String
        }
    }

    private let session: URLSession

    /// Creates a client without contacting Deepgram.
    ///
    /// - Parameters:
    ///   - session: sends the requests, and is replaced in tests by a session with a stubbed protocol
    public init(session: URLSession = .shared) {
        self.session = session
    }

    /// Transcribes one complete recording with Deepgram's pre-recorded speech-to-text API.
    ///
    /// The recording is sent once, in one HTTPS request, to the Nova-3 English model. A failed request is never
    /// retried, because Deepgram may already have billed it, and the user can simply dictate again.
    ///
    /// - Parameters:
    ///   - audio: a 16 kHz, 16-bit mono WAV file
    ///   - apiKey: the user's Deepgram key, with surrounding whitespace ignored
    /// - Returns: the transcript as spoken, trimmed and never empty
    /// - Throws: TranscriberError for any problem, including the network, or URLError if the task is cancelled
    public func transcribe(audio: Data, apiKey: String) async throws -> String {
        // Require a key before sending anything
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw TranscriberError.missingKey }

        // Upload the recording once, reporting a network problem as a Deepgram failure
        let request = Self.request(apiKey: key)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.upload(for: request, from: audio)
        } catch let error as URLError where error.code != .cancelled {
            throw TranscriberError(error)
        }

        // Reject unsuccessful replies without reading them
        guard let http = response as? HTTPURLResponse else { throw TranscriberError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw TranscriberError.service(status: http.statusCode)
        }
        return try Self.transcript(from: data)
    }

    /// Builds the upload request for one recording.
    ///
    /// The query names the model and the language, and asks for basic punctuation with filler words such as
    /// "um" kept. Deepgram returns the words as spoken, and the cleaner does the rest.
    ///
    /// - Parameters:
    ///   - apiKey: the trimmed, non-empty API key
    /// - Returns: a POST request whose body is to be the WAV recording
    static func request(apiKey: String) -> URLRequest {
        let url = endpoint.appending(queryItems: [
            URLQueryItem(name: "model", value: "nova-3"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "punctuate", value: "true"),
            URLQueryItem(name: "filler_words", value: "true"),
        ])
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("audio/wav", forHTTPHeaderField: "Content-Type")
        return request
    }

    /// Reads the transcript from a Deepgram response body.
    ///
    /// Deepgram returns much more than Sotto reads, such as word timings and confidence scores. Sotto records
    /// mono, so there is one channel, and its alternatives come best first.
    ///
    /// - Parameters:
    ///   - data: the body of a successful `/v1/listen` response
    /// - Returns: the trimmed transcript of the first channel's best alternative
    /// - Throws: TranscriberError.invalidResponse for a body with no transcript, or noSpeech for a blank one
    public static func transcript(from data: Data) throws -> String {
        // Find the best alternative of the only channel
        guard let response = try? JSONDecoder().decode(Response.self, from: data),
            let alternative = response.results.channels.first?.alternatives.first
        else { throw TranscriberError.invalidResponse }

        // Refuse to return an empty transcript, so nothing blank is ever pasted
        let text = alternative.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranscriberError.noSpeech }
        return text
    }
}

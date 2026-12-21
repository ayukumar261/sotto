// Apple
import Foundation

public protocol Transcriber {
    func transcribe(audio: Data, apiKey: String) async throws -> String
}

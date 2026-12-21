// Apple
import Foundation

// Internal
@testable import SottoCore

// Testing
import Testing

extension NetworkTests {
    @Suite("Anthropic")
    struct AnthropicTests {
        @Test("Asks Haiku 5.5 for one reply, with thinking off and no sampling settings")
        func requestBody() throws {
            let context = Context(windowTitle: "Corbyn AI")
            let request = try Anthropic.request(transcript: "Hello Corbin.", context: context, apiKey: "key")
            let json = try body(of: request)

            #expect(json["model"] as? String == "claude-haiku-5-5")
            #expect(json["system"] as? String == Anthropic.system)
            #expect(json["thinking"] as? [String: String] == ["type": "disabled"])
            #expect(json["temperature"] == nil)
            let messages = try #require(json["messages"] as? [[String: String]])
            let expected = Anthropic.message(transcript: "Hello Corbin.", context: context)
            #expect(messages == [["role": "user", "content": expected]])
        }

        @Test("Sends the same prompt that the eval reads from Evals/prompt.txt")
        func sharedPrompt() throws {
            // Climb from this file to the project folder
            var root = URL(fileURLWithPath: #filePath)
            for _ in 0..<4 { root.deleteLastPathComponent() }

            let prompt = try String(contentsOf: root.appendingPathComponent("Evals/prompt.txt"), encoding: .utf8)
            #expect(prompt.trimmingCharacters(in: .newlines) == Anthropic.system)
        }

        @Test(
            "Lets longer transcripts use more output tokens, within limits",
            arguments: [(10, 256), (1000, 1000), (20000, 8192)]
        )
        func outputLimit(length: Int, expected: Int) throws {
            let transcript = String(repeating: "a", count: length)
            let request = try Anthropic.request(transcript: transcript, context: .empty, apiKey: "key")
            #expect(try body(of: request)["max_tokens"] as? Int == expected)
        }

        @Test("Joins the text blocks and skips any others")
        func textBlocks() throws {
            let content =
                #"[{"type":"thinking","thinking":"…"},{"type":"text","text":"<text>Hi"},"#
                + #"{"type":"text","text":"</text>"}]"#
            #expect(try Anthropic.reply(from: message(content: content)) == "<text>Hi</text>")
        }

        @Test("Rejects replies that refused or ran out of tokens", arguments: ["refusal", "max_tokens"])
        func unfinished(stopReason: String) {
            #expect(throws: CleanerError.unusableReply) {
                try Anthropic.reply(from: message(text: "<text>Hi</text>", stopReason: stopReason))
            }
        }

        @Test("Rejects bodies that aren't messages", arguments: ["{}", "not json", #"{"content":"text"}"#])
        func malformed(body: String) {
            #expect(throws: CleanerError.invalidResponse) {
                try Anthropic.reply(from: Data(body.utf8))
            }
        }

        @Test("Sends the transcript once with the trimmed key, and returns the correction")
        func correction() async throws {
            let session = Stub.session { _ in (200, message(text: "<text>Hello Corbyn.</text>")) }
            defer { session.invalidateAndCancel() }

            let text = try await Anthropic(session: session)
                .clean("Hello Corbin.", context: .empty, apiKey: " test-key\n")

            #expect(text == "Hello Corbyn.")
            let request = try #require(Stub.requests.first)
            #expect(Stub.requests.count == 1)
            #expect(request.httpMethod == "POST")
            #expect(request.url?.absoluteString == "https://api.anthropic.com/v1/messages")
            #expect(request.value(forHTTPHeaderField: "x-api-key") == "test-key")
            #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
            #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        }

        @Test("Reports a rejected key and does not retry")
        func rejectedKey() async {
            let session = Stub.session { _ in (401, Data()) }
            defer { session.invalidateAndCancel() }

            await #expect(throws: CleanerError.service(status: 401)) {
                try await Anthropic(session: session).clean("Hello.", context: .empty, apiKey: "invalid")
            }
            #expect(Stub.requests.count == 1)
        }

        @Test("Never contacts Anthropic without a key")
        func missingKey() async {
            let session = Stub.session { _ in (200, Data()) }
            defer { session.invalidateAndCancel() }

            await #expect(throws: CleanerError.missingKey) {
                try await Anthropic(session: session).clean("Hello.", context: .empty, apiKey: " \n")
            }
            #expect(Stub.requests.isEmpty)
        }

        @Test("Lists the known context in order, then the dictation")
        func fullMessage() {
            let context = Context(
                appName: "Notes",
                windowTitle: "Corbyn AI",
                textBefore: "Ask Corbyn about",
                textAfter: "tomorrow."
            )
            let message = Anthropic.message(transcript: "the launch", context: context)
            #expect(
                message == """
                    <app>Notes</app>
                    <window>Corbyn AI</window>
                    <text_before_cursor>
                    Ask Corbyn about
                    </text_before_cursor>
                    <text_after_cursor>
                    tomorrow.
                    </text_after_cursor>
                    <dictation>
                    the launch
                    </dictation>
                    """
            )
        }

        @Test("Sends only the dictation when nothing else is known")
        func bareMessage() {
            let message = Anthropic.message(transcript: "Hello.", context: .empty)
            #expect(message == "<dictation>\nHello.\n</dictation>")
        }

        @Test("Takes the trimmed text between the tags")
        func tagged() {
            let reply = "<text>\n  Let's meet Wednesday.\n</text>"
            #expect(Anthropic.correction(from: reply) == "Let's meet Wednesday.")
        }

        @Test(
            "Rejects replies without a usable correction",
            arguments: [
                "Let's meet Wednesday.",
                "<text>   </text>",
                "</text>Let's meet Wednesday.<text>",
            ]
        )
        func rejected(reply: String) {
            #expect(Anthropic.correction(from: reply) == nil)
        }

        /// Decodes a request's JSON body.
        ///
        /// - Parameters:
        ///   - request: the request the client built or sent
        /// - Returns: the body's top-level fields by name
        /// - Throws: an error if the request has no body or the body isn't a JSON object
        private func body(of request: URLRequest) throws -> [String: Any] {
            let data = try #require(request.httpBody)
            return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        }

        /// Builds a Messages response with one text block.
        ///
        /// - Parameters:
        ///   - text: the text the model replies with
        ///   - stopReason: why the model stopped, which is `end_turn` when it finished normally
        /// - Returns: the response body
        private func message(text: String, stopReason: String = "end_turn") -> Data {
            let block = try? JSONSerialization.data(withJSONObject: [["type": "text", "text": text]])
            return message(content: String(decoding: block ?? Data(), as: UTF8.self), stopReason: stopReason)
        }

        /// Builds a Messages response around a content array.
        ///
        /// - Parameters:
        ///   - content: the content array, as JSON
        ///   - stopReason: why the model stopped, which is `end_turn` when it finished normally
        /// - Returns: the response body
        private func message(content: String, stopReason: String = "end_turn") -> Data {
            Data(#"{"type":"message","role":"assistant","content":\#(content),"stop_reason":"\#(stopReason)"}"#.utf8)
        }
    }
}

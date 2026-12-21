// Apple
import Foundation

// Testing
import Testing

@Suite("Network", .serialized)
struct NetworkTests {
    final class Stub: URLProtocol {
        // Responder
        static var respond: (URLRequest) -> (status: Int, body: Data) = { _ in (500, Data()) }

        // Requests
        private(set) static var requests: [URLRequest] = []

        /// Creates a session whose requests are answered by a test instead of the network, and recorded.
        ///
        /// The stub's state is static, so two suites using it in parallel would answer each other's requests.
        /// `NetworkTests` runs its suites one at a time, which is why the stub lives inside it. Earlier
        /// recorded requests are cleared.
        ///
        /// - Parameters:
        ///   - respond: gives the status code and body for each request
        /// - Returns: an ephemeral session, to be invalidated when the test ends
        static func session(respond: @escaping (URLRequest) -> (status: Int, body: Data)) -> URLSession {
            self.respond = respond
            requests = []
            let configuration = URLSessionConfiguration.ephemeral
            configuration.protocolClasses = [Stub.self]
            return URLSession(configuration: configuration)
        }

        /// Claims every request, so that none reaches the network.
        ///
        /// - Returns: true, always
        override class func canInit(with _: URLRequest) -> Bool { true }

        /// Leaves a request as it is.
        ///
        /// - Parameters:
        ///   - request: the request to send
        /// - Returns: the same request, unchanged
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        /// Records the request and answers it with the test's status code and body.
        override func startLoading() {
            Self.requests.append(request)
            let (status, body) = Self.respond(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        }

        /// Does nothing, because every answer is delivered at once.
        override func stopLoading() {}
    }
}

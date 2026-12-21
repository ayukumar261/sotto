// Apple
import Foundation

// Internal
@testable import Sotto

// Testing
import Testing

@Suite("Recorder")
struct RecorderTests {
    @Test("Reports silence while nothing is recording")
    func silence() {
        #expect(Recorder().level == 0)
    }

    @Test("Has no recording to hand back before one starts")
    func nothingRecorded() {
        #expect(throws: CocoaError(.fileNoSuchFile)) {
            try Recorder().finish()
        }
    }

    @Test("Can be cancelled when nothing is recording, and still has nothing to hand back")
    func cancelIdle() {
        let recorder = Recorder()
        recorder.cancel()
        recorder.cancel()
        #expect(throws: CocoaError(.fileNoSuchFile)) {
            try recorder.finish()
        }
    }
}

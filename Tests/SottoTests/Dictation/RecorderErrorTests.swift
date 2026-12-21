// Internal
@testable import Sotto

// Testing
import Testing

@Suite("RecorderError")
struct RecorderErrorTests {
    @Test("Says the microphone failed when recording can't start")
    func description() {
        #expect(RecorderError.couldNotStart.localizedDescription == "Microphone failed.")
    }
}

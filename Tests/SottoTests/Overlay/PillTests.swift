// Internal
@testable import Sotto

// Testing
import Testing

@Suite("Pill")
@MainActor
struct PillTests {
    @Test("Starts idle and silent")
    func initial() {
        let model = Pill.Model()
        #expect(model.phase == .idle)
        #expect(model.level == 0)
        #expect(model.tick == 0)
    }

    @Test("Counts each level sample, rising at once and easing down")
    func push() {
        let model = Pill.Model()
        model.push(level: 0.8)
        #expect(model.level == 0.8)
        model.push(level: 0)
        #expect(abs(model.level - 0.56) < 1e-9)
        #expect(model.tick == 2)
    }

    @Test("Reset returns the bars to silence for a new recording")
    func reset() {
        let model = Pill.Model()
        model.push(level: 0.8)
        model.reset()
        #expect(model.level == 0)
        #expect(model.tick == 0)
    }
}

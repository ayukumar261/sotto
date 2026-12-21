// Apple
import Foundation

// Internal
@testable import SottoCore

// Testing
import Testing

@Suite("Waveform")
struct WaveformTests {
    @Test("Silence draws every bar at the minimum height")
    func silence() {
        let flat = Array(repeating: Waveform.minHeight, count: Waveform.barCount)
        #expect(Waveform.speech(level: 0, tick: 7) == flat)
    }

    @Test("Speech stays within the bar heights, symmetric around the middle", arguments: [0.3, 1.0])
    func speech(level: Double) {
        for tick in 0..<50 {
            let heights = Waveform.speech(level: level, tick: tick)
            #expect(heights.count == Waveform.barCount)
            #expect(heights.allSatisfy { (Waveform.minHeight...Waveform.maxHeight).contains($0) })
            #expect(heights == heights.reversed())
        }
    }

    @Test("Louder speech makes the middle bar taller")
    func louder() {
        let middle = Waveform.barCount / 2
        #expect(Waveform.speech(level: 0.8, tick: 3)[middle] > Waveform.speech(level: 0.2, tick: 3)[middle])
    }

    @Test("The transcribing ripple stays low and symmetric")
    func ripple() {
        for time in stride(from: 0.0, to: 3.0, by: 0.1) {
            let heights = Waveform.ripple(time: time)
            #expect(heights.count == Waveform.barCount)
            #expect(heights.allSatisfy { $0 >= Waveform.minHeight && $0 < 9 })
            #expect(heights == heights.reversed())
        }
    }

    @Test("The level jumps up at once, and eases down keeping 70% of the old level")
    func smooth() {
        #expect(Waveform.smooth(0, toward: 0.8) == 0.8)
        #expect(abs(Waveform.smooth(1, toward: 0) - 0.7) < 1e-9)
        #expect(Waveform.smooth(0, toward: 4) == 1)
        #expect(Waveform.smooth(0, toward: -1) == 0)
    }

    @Test(
        "Maps microphone power from -55 dBFS (silence) to -10 dBFS (full)",
        arguments: [(-80.0, 0.0), (-55.0, 0.0), (-32.5, pow(0.5, 1.5)), (-10.0, 1.0), (0.0, 1.0)]
    )
    func decibels(input: Double, expected: Double) {
        #expect(abs(Waveform.level(decibels: input) - expected) < 1e-9)
    }
}

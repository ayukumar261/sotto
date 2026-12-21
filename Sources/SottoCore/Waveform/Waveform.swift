// Apple
import Foundation

public enum Waveform {
    // Constants
    public static let barCount = 25
    public static let minHeight = 2.0
    public static let maxHeight = 26.0
    private static let middle = barCount / 2
    private static let release = 0.7
    private static let silenceDecibels = -55.0
    private static let fullScaleDecibels = -10.0

    /// Converts a microphone power reading to a level for the live bars.
    ///
    /// Readings at or below -55 dBFS count as silence and -10 dBFS fills the bars. The curve keeps quiet room
    /// noise low while normal speech fills most of the range.
    ///
    /// - Parameters:
    ///   - decibels: the recorder's average power, in dBFS
    /// - Returns: a level from 0 to 1
    public static func level(decibels: Double) -> Double {
        let linear = (decibels - silenceDecibels) / (fullScaleDecibels - silenceDecibels)
        return pow(max(0, min(1, linear)), 1.5)
    }

    /// Smooths the level toward a new sample, so that the bars follow the voice without flickering.
    ///
    /// The level jumps up as soon as speech gets louder. When speech gets quieter it eases down, keeping the
    /// `release` share of the old level.
    ///
    /// - Parameters:
    ///   - level: the smoothed level so far, from 0 to 1
    ///   - sample: the newest level, with values outside 0 to 1 clamped
    /// - Returns: the new smoothed level, from 0 to 1
    public static func smooth(_ level: Double, toward sample: Double) -> Double {
        let value = max(0, min(1, sample))
        return value > level ? value : level * release + value * (1 - release)
    }

    /// Works out the bar heights for live speech at the current microphone level.
    ///
    /// The bars swell from the middle, because a bell curve scales each bar by its distance from the centre bar.
    /// Heights are in points, from `minHeight` to `maxHeight`, so a view can draw them as they are.
    ///
    /// - Parameters:
    ///   - level: the smoothed microphone level, from 0 for silence to 1
    ///   - tick: the count of samples so far, which reshuffles a small per-bar variation so steady speech looks alive
    /// - Returns: `barCount` heights, symmetric around the middle bar
    public static func speech(level: Double, tick: Int) -> [Double] {
        bars { distance in level * bell(distance) * (0.65 + 0.35 * noise(tick &* 31 &+ distance)) }
    }

    /// Works out the bar heights for the low ripple shown while a recording is being transcribed.
    ///
    /// - Parameters:
    ///   - time: seconds on any steady clock, so that the ripple travels outward as time passes
    /// - Returns: `barCount` heights, symmetric around the middle bar
    public static func ripple(time: Double) -> [Double] {
        bars { distance in 0.04 + 0.22 * bell(distance) * (sin(time * 5 - Double(distance) * 0.55) + 1) / 2 }
    }

    /// Builds every bar from its fraction of the full height.
    ///
    /// - Parameters:
    ///   - fraction: gives a bar's height from 0 to 1 for its distance from the middle bar
    /// - Returns: `barCount` heights in points
    private static func bars(_ fraction: (Int) -> Double) -> [Double] {
        (0..<barCount).map { index in
            minHeight + fraction(abs(index - middle)) * (maxHeight - minHeight)
        }
    }

    /// Scales a bar by the bell curve that makes the middle bars tallest.
    ///
    /// - Parameters:
    ///   - distance: how many bars away from the middle bar this one is
    /// - Returns: 1 at the middle, falling to about 0.06 at the ends
    private static func bell(_ distance: Int) -> Double {
        exp(-Double(distance * distance) / 50)
    }

    /// Makes a repeatable pseudo-random value for an integer seed.
    ///
    /// - Parameters:
    ///   - seed: any integer, where the same seed always gives the same value
    /// - Returns: a value from 0 up to, but not including, 1
    private static func noise(_ seed: Int) -> Double {
        let x = sin(Double(seed % 100_003) * 127.1 + 311.7) * 43758.5453
        return x - x.rounded(.down)
    }
}

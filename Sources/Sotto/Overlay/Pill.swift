// Apple
import SwiftUI

// Internal
import SottoCore

struct Pill: View {
    // Constants
    static let panelSize = NSSize(width: 420, height: 120)
    private static let stillTime = 3.7

    @MainActor
    final class Model: ObservableObject {
        @Published var phase = Dictation.Phase.idle
        @Published private(set) var level = 0.0
        private(set) var tick = 0

        /// Returns the bars to silence before a new recording.
        func reset() {
            tick = 0
            level = 0
        }

        /// Adds one microphone level sample to the smoothed level that drives the live bars.
        ///
        /// - Parameters:
        ///   - sample: the microphone level, from 0 to 1
        func push(level sample: Double) {
            // Count the sample first, because setting the level is what redraws the bars
            tick &+= 1
            level = Waveform.smooth(level, toward: sample)
        }
    }

    @ObservedObject var model: Model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let shape = RoundedRectangle(cornerRadius: Style.radius, style: .continuous)

    /// Draws the gray pill at the bottom of the screen.
    ///
    /// The view fills a fixed, transparent panel. The pill sits at the panel's bottom centre and sizes itself to
    /// its content, so the panel never has to move or resize between states.
    ///
    /// - Returns: the pill, placed inside the panel
    var body: some View {
        content
            .font(Style.font)
            .foregroundStyle(Style.ink)
            .frame(height: Style.height)
            .background(Style.fill, in: shape)
            .overlay(shape.strokeBorder(Style.hairline, lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.16), radius: 7, y: 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 14)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: model.phase)
            .environment(\.colorScheme, .dark)
    }

    /// Picks what goes inside the pill for the current phase.
    ///
    /// Recording shows live bars that follow the microphone. Transcribing and pasting show dim, rippling bars.
    /// The four results each show an icon and a word or two, which for a failure is its reason. Idle draws
    /// nothing, which stops the animations while the panel is off screen.
    ///
    /// - Returns: the bars or the label for the phase
    @ViewBuilder private var content: some View {
        switch model.phase {
        case .recording:
            Bars(heights: Waveform.speech(level: model.level, tick: model.tick))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: model.tick)
                .padding(.horizontal, Style.leading)
                .accessibilityLabel("Listening")
        case .transcribing, .pasting:
            animatedBars(Waveform.ripple)
                .opacity(0.5)
                .accessibilityLabel("Transcribing")
        case .pasted:
            Status(symbol: "checkmark", title: "Pasted")
        case .copied:
            Status(symbol: "doc.on.doc", title: "Copied")
        case .cancelled:
            Status(symbol: "xmark", title: "Cancelled")
        case .failed(let reason):
            Status(symbol: "exclamationmark.circle.fill", title: reason, isAlert: true)
        case .idle:
            EmptyView()
        }
    }

    /// Draws bars that move on their own, redrawn up to 30 times a second.
    ///
    /// With Reduce Motion on, the bars stay frozen at `stillTime`, a moment partway through the ripple.
    ///
    /// - Parameters:
    ///   - heights: gives the bar heights for a moment in time, in seconds
    /// - Returns: the bars, inset like the other states
    private func animatedBars(_ heights: @escaping (Double) -> [Double]) -> some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1 : 1.0 / 30.0)) { context in
            Bars(heights: heights(reduceMotion ? Self.stillTime : context.date.timeIntervalSinceReferenceDate))
        }
        .padding(.horizontal, Style.leading)
    }
}

struct Bars: View {
    // Constants
    private static let barWidth: CGFloat = 2
    private static let spacing: CGFloat = 2.5

    let heights: [Double]

    /// Draws one thin capsule per height, centred vertically.
    ///
    /// The heights are in points, usually `Waveform.barCount` of them.
    ///
    /// - Returns: the bars, in a row as tall as the tallest bar can be
    var body: some View {
        HStack(spacing: Self.spacing) {
            ForEach(heights.indices, id: \.self) { index in
                Capsule().frame(width: Self.barWidth, height: heights[index])
            }
        }
        .frame(height: Waveform.maxHeight)
        .accessibilityElement(children: .ignore)
    }
}

struct Status: View {
    let symbol: String
    let title: String
    var isAlert = false

    /// Draws one icon and one label, with the same box and spacing in every result state.
    ///
    /// The symbol is an SF Symbol name, and the title is a few words, such as "Pasted" or "Deepgram failed.".
    ///
    /// - Returns: the icon and the title side by side
    var body: some View {
        HStack(spacing: Style.gap) {
            icon
                .font(Style.iconFont)
                .frame(width: Style.iconBox, height: Style.iconBox)
            Text(title).lineLimit(1)
        }
        .padding(.leading, Style.leading)
        .padding(.trailing, Style.trailing)
        .accessibilityElement(children: .combine)
    }

    /// Draws the symbol, in white on red when the label is an alert.
    ///
    /// - Returns: the icon image
    @ViewBuilder private var icon: some View {
        if isAlert {
            Image(systemName: symbol)
                .symbolRenderingMode(.palette)
                .foregroundStyle(Color.white, Style.alert)
        } else {
            Image(systemName: symbol)
        }
    }
}

enum Style {
    // Constants
    static let fill = Color(red: 0x48 / 255, green: 0x48 / 255, blue: 0x4A / 255)
    static let ink = Color(red: 0xF2 / 255, green: 0xF2 / 255, blue: 0xF7 / 255)
    static let alert = Color(red: 1, green: 0x45 / 255, blue: 0x3A / 255)
    static let hairline = Color.white.opacity(0.12)

    static let height: CGFloat = 42
    static let radius: CGFloat = 12
    static let leading: CGFloat = 15
    static let trailing: CGFloat = 17

    static let font = Font.system(size: 13, weight: .regular)
    static let iconFont = Font.system(size: 12, weight: .medium)
    static let iconBox: CGFloat = 14
    static let gap: CGFloat = 8
}

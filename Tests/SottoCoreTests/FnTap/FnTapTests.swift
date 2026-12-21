// Internal
@testable import SottoCore

// Testing
import Testing

@Suite("FnTap")
struct FnTapTests {
    @Test("Each standalone tap toggles exactly once, on release")
    func standaloneTaps() {
        // Send Fn down, a repeated down report, release, and a repeated release, three times over
        let tap: [Event] = [.fnDown, .fnDown, .fnUp, .fnUp]
        let toggles = [false, false, true, false]
        #expect(taps(tap + tap + tap) == toggles + toggles + toggles)
    }

    @Test("A key pressed while Fn is held, as in Fn-Delete, cancels the tap but not the next one")
    func otherKeyCancels() {
        #expect(taps([.fnDown, .key, .fnUp, .fnDown, .fnUp]) == [false, false, false, false, true])
    }

    @Test("A modifier pressed while Fn is held cancels the tap")
    func modifierDuringTap() {
        #expect(taps([.fnDown, .shiftWhileFnHeld, .fnUp]) == [false, false, false])
    }

    @Test("A modifier already held when Fn goes down cancels the tap")
    func modifierBeforeTap() {
        #expect(taps([.fnDownWithShift, .fnUp]) == [false, false])
    }

    @Test("Flag changes from other keys never toggle")
    func otherFlags() {
        #expect(taps([.otherFlags(fnDown: true), .otherFlags(fnDown: false)]) == [false, false])
    }

    @Test("Reset forgets a press in progress")
    func reset() {
        #expect(taps([.fnDown, .reset, .fnUp]) == [false, false, false])
    }

    enum Event {
        case fnDown
        case fnUp
        case fnDownWithShift
        case shiftWhileFnHeld
        case otherFlags(fnDown: Bool)
        case key
        case reset
    }

    /// Feeds keyboard events to a new recognizer in order, as `Keyboard` would report them.
    ///
    /// - Parameters:
    ///   - events: the events to feed
    /// - Returns: for each event, whether it completed a tap
    private func taps(_ events: [Event]) -> [Bool] {
        var fn = FnTap()
        return events.map { event in
            switch event {
            case .fnDown:
                return fn.flagsChanged(isFnKey: true, fnDown: true, otherModifiers: false)
            case .fnUp:
                return fn.flagsChanged(isFnKey: true, fnDown: false, otherModifiers: false)
            case .fnDownWithShift:
                return fn.flagsChanged(isFnKey: true, fnDown: true, otherModifiers: true)
            case .shiftWhileFnHeld:
                return fn.flagsChanged(isFnKey: false, fnDown: true, otherModifiers: true)
            case .otherFlags(let fnDown):
                return fn.flagsChanged(isFnKey: false, fnDown: fnDown, otherModifiers: false)
            case .key:
                fn.otherKeyPressed()
                return false
            case .reset:
                fn.reset()
                return false
            }
        }
    }
}

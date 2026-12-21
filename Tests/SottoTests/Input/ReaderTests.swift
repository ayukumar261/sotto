// Apple
import AppKit

// Internal
@testable import Sotto
import SottoCore

// Testing
import Testing

@Suite("Reader")
struct ReaderTests {
    @Test("Reads nothing when no input had focus")
    func noTarget() {
        #expect(Reader.read(nil) == .empty)
    }

    @Test("Reads only the app's name when the app exposes no input")
    func noInput() {
        let pid = ProcessInfo.processInfo.processIdentifier
        let name = NSRunningApplication(processIdentifier: pid)?.localizedName
        #expect(Reader.read(Target(pid: pid, element: nil)) == Context(appName: name))
    }

    @Test("Cuts the whole text at the cursor, counting UTF-16 units as Accessibility does")
    func cursor() {
        let (before, after) = Reader.cut("Hi 👋 there", at: CFRange(location: 5, length: 0))
        #expect(before == "Hi 👋")
        #expect(after == " there")
    }

    @Test("Leaves out the selection, which the paste will replace")
    func selection() {
        let (before, after) = Reader.cut("Hello world!", at: CFRange(location: 6, length: 5))
        #expect(before == "Hello ")
        #expect(after == "!")
    }

    @Test(
        "Moves a cursor reported outside the text inside it",
        arguments: [(-3, 0, "", "Hello"), (2, 99, "He", ""), (99, 0, "Hello", "")]
    )
    func outside(location: Int, length: Int, before: String, after: String) {
        let cut = Reader.cut("Hello", at: CFRange(location: location, length: length))
        #expect(cut.before == before)
        #expect(cut.after == after)
    }
}

// Apple
import AppKit

// Internal
@testable import Sotto

// Testing
import Testing

@Suite("Paster")
@MainActor
struct PasterTests {
    @Test("Leaves the text on the clipboard when there is no input, or the input can't be confirmed")
    func copies() async throws {
        let frontmost = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
        for target in [nil, Target(pid: frontmost, element: nil)] {
            let pasteboard = NSPasteboard.withUniqueName()
            defer { pasteboard.releaseGlobally() }
            pasteboard.clearContents()
            pasteboard.setString("Copied earlier", forType: .string)

            let pasted = try await Paster.insert("Hello Corbyn.", into: target, pasteboard: pasteboard)

            #expect(!pasted)
            #expect(pasteboard.string(forType: .string) == "Hello Corbyn.")
        }
    }

    @Test("Puts back every type of every item, so rich text returns exactly as it was")
    func restore() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let rtf = Data(#"{\rtf1 {\b Bold}}"#.utf8)
        let first = NSPasteboardItem()
        first.setString("Bold", forType: .string)
        first.setData(rtf, forType: .rtf)
        let second = NSPasteboardItem()
        second.setString("Plain", forType: .string)
        pasteboard.clearContents()
        pasteboard.writeObjects([first, second])

        let snapshot = Paster.snapshot(of: pasteboard)
        pasteboard.clearContents()
        pasteboard.setString("Hello Corbyn.", forType: .string)
        Paster.restore(snapshot, to: pasteboard)

        let items = pasteboard.pasteboardItems ?? []
        #expect(items.count == 2)
        #expect(items.first?.string(forType: .string) == "Bold")
        #expect(items.first?.data(forType: .rtf) == rtf)
        #expect(items.last?.string(forType: .string) == "Plain")
    }

    @Test("Puts back an empty clipboard as empty")
    func restoreEmpty() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()

        let snapshot = Paster.snapshot(of: pasteboard)
        pasteboard.setString("Hello Corbyn.", forType: .string)
        Paster.restore(snapshot, to: pasteboard)

        #expect(pasteboard.pasteboardItems?.isEmpty ?? true)
    }
}

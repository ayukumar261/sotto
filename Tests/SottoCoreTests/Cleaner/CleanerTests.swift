// Internal
@testable import SottoCore

// Testing
import Testing

@Suite("Context")
struct ContextTests {
    @Test("Keeps only the text nearest the cursor")
    func nearestText() {
        let before = String(repeating: "a", count: 5000) + "end"
        let after = "start" + String(repeating: "b", count: 5000)
        let context = Context(textBefore: before, textAfter: after)

        #expect(context.textBefore.count == Context.maxTextBefore)
        #expect(context.textBefore.hasSuffix("end"))
        #expect(context.textAfter.count == Context.maxTextAfter)
        #expect(context.textAfter.hasPrefix("start"))
    }

    @Test("Trims names, drops blank ones, and shortens long ones")
    func names() {
        let long = String(repeating: "t", count: 500)
        let context = Context(appName: "  Notes\n", windowTitle: long)
        #expect(context.appName == "Notes")
        #expect(context.windowTitle?.count == Context.maxName)
        #expect(Context(appName: " ", windowTitle: "").appName == nil)
        #expect(Context(appName: " ", windowTitle: "").windowTitle == nil)
    }
}

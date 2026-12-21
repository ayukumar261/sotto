// Apple
import AppKit

// Internal
@testable import Sotto

// Testing
import Testing

@Suite("MainMenu")
@MainActor
struct MainMenuTests {
    @Test("Settings… opens Settings with Command-Comma")
    func settings() throws {
        var opened = 0
        let item = try #require(menu(at: 0, onSettings: { opened += 1 }).item(withTitle: "Settings…"))

        _ = (item.target as? NSObject)?.perform(item.action)

        #expect(item.keyEquivalent == ",")
        #expect(opened == 1)
    }

    @Test("Quit Sotto ends the app with Command-Q")
    func quit() throws {
        let item = try #require(menu(at: 0).item(withTitle: "Quit Sotto"))
        #expect(item.action == #selector(NSApplication.terminate(_:)))
        #expect(item.keyEquivalent == "q")
    }

    @Test(
        "The Edit menu sends the standard commands to the text field with focus",
        arguments: [
            ("Undo", "undo:", "z", false),
            ("Redo", "redo:", "z", true),
            ("Cut", "cut:", "x", false),
            ("Copy", "copy:", "c", false),
            ("Paste", "paste:", "v", false),
            ("Select All", "selectAll:", "a", false),
        ]
    )
    func edit(title: String, action: String, key: String, shift: Bool) throws {
        let item = try #require(menu(at: 1).item(withTitle: title))
        #expect(item.action == Selector(action))
        #expect(item.keyEquivalent == key)
        #expect(item.keyEquivalentModifierMask == (shift ? [.command, .shift] : [.command]))
    }

    /// Builds the main menu and opens one of its menus.
    ///
    /// - Parameters:
    ///   - index: 0 for the Sotto menu, or 1 for the Edit menu
    ///   - onSettings: runs when Settings… is chosen
    /// - Returns: the menu at that position in the menu bar
    private func menu(at index: Int, onSettings: @escaping () -> Void = {}) -> NSMenu {
        MainMenu.make(onSettings: onSettings).items[index].submenu ?? NSMenu()
    }
}

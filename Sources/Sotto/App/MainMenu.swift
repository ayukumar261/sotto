// Apple
import AppKit

enum MainMenu {
    private final class Item: NSMenuItem {
        private let handler: () -> Void

        /// Creates an enabled menu item that runs a closure when chosen.
        ///
        /// AppKit menu items call an Objective-C selector on a target. This item is its own target, so menus can be
        /// built from closures instead of `@objc` methods spread across the app.
        ///
        /// - Parameters:
        ///   - title: the item's label
        ///   - keyEquivalent: the Command-key shortcut, or an empty string for none
        ///   - handler: runs on the main thread when the user chooses the item
        init(title: String, keyEquivalent: String = "", handler: @escaping () -> Void) {
            self.handler = handler
            super.init(title: title, action: #selector(run), keyEquivalent: keyEquivalent)
            target = self
        }

        /// Stops the app, because this item is only ever created in code.
        @available(*, unavailable, message: "This item is only created in code")
        required init(coder _: NSCoder) {
            fatalError("This item is only created in code")
        }

        /// Runs the handler when the user chooses the item.
        @objc private func run() {
            handler()
        }
    }

    /// Builds the app's main menu, which holds the Sotto menu and an Edit menu.
    ///
    /// Sotto creates its windows in code, so without this menu Command-key edits such as Paste and Select All
    /// would never reach text fields, including the API key field in Settings.
    ///
    /// - Parameters:
    ///   - onSettings: opens the Settings window, for Sotto › Settings… or Command-Comma
    /// - Returns: a menu to install as `NSApp.mainMenu`
    static func make(onSettings: @escaping () -> Void) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(submenuItem(appMenu(onSettings: onSettings)))
        menu.addItem(submenuItem(editMenu()))
        return menu
    }

    /// Builds the Sotto menu, with Settings and Quit.
    ///
    /// - Parameters:
    ///   - onSettings: opens the Settings window
    /// - Returns: the menu shown under the app's name
    private static func appMenu(onSettings: @escaping () -> Void) -> NSMenu {
        let menu = NSMenu(title: "Sotto")
        menu.addItem(Item(title: "Settings…", keyEquivalent: ",", handler: onSettings))
        menu.addItem(.separator())
        menu.addItem(
            NSMenuItem(title: "Quit Sotto", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        )
        return menu
    }

    /// Builds the Edit menu from the standard commands, which go to whichever text field has focus.
    ///
    /// - Returns: the Edit menu
    private static func editMenu() -> NSMenu {
        let menu = NSMenu(title: "Edit")
        menu.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(redo)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        menu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        menu.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        menu.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        return menu
    }

    /// Wraps a menu in the item that the menu bar needs to show it.
    ///
    /// - Parameters:
    ///   - submenu: the menu to show
    /// - Returns: an item whose submenu is the menu
    private static func submenuItem(_ submenu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem()
        item.submenu = submenu
        return item
    }
}

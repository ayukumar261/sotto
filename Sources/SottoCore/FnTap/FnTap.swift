public struct FnTap {
    private var isDown = false
    private var usedWithAnotherKey = false

    /// Creates a recognizer with no press in progress.
    public init() {}

    /// Feeds one modifier-flags change and reports whether it completes a tap of the Fn (Globe) key on its own.
    ///
    /// A tap counts when Fn is released, and only if no other key or modifier was used while it was down. That
    /// keeps shortcuts such as Fn-Delete and Fn-F1 working normally. The recognizer sees key codes and modifier
    /// flags only, never typed text.
    ///
    /// - Parameters:
    ///   - isFnKey: whether the change came from the Fn key itself
    ///   - fnDown: whether Fn is down after the change
    ///   - otherModifiers: whether Shift, Control, Option, or Command is down
    /// - Returns: true exactly once per standalone tap, when Fn is released
    public mutating func flagsChanged(isFnKey: Bool, fnDown: Bool, otherModifiers: Bool) -> Bool {
        // Treat another modifier pressed while Fn is held as a shortcut
        guard isFnKey else {
            if isDown && otherModifiers { usedWithAnotherKey = true }
            return false
        }

        // Start a new press when Fn goes down, already spoiled if a modifier is held
        if fnDown {
            if !isDown { usedWithAnotherKey = otherModifiers }
            isDown = true
            return false
        }

        // Count the release as a tap only if nothing else was used meanwhile
        let isTap = isDown && !usedWithAnotherKey && !otherModifiers
        reset()
        return isTap
    }

    /// Records a non-modifier key press, which turns a held Fn into a shortcut.
    public mutating func otherKeyPressed() {
        if isDown { usedWithAnotherKey = true }
    }

    /// Forgets any press in progress, for example after macOS paused the event tap.
    public mutating func reset() {
        isDown = false
        usedWithAnotherKey = false
    }
}

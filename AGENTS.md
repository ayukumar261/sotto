# Sotto

Notes for anyone changing Sotto's code, people and coding agents alike. [README.md](README.md) covers using the app.

## Layout

```
Package.swift                SwiftPM manifest for SottoCore, the Sotto app, and the tests
Makefile                     Build, run, test, lint, and format commands
Resources/
  Info.plist                 Bundle identifier, version, and microphone prompt
  AppIcon.png                The app icon, a 1024-pixel image to edit in any image editor
scripts/
  app.sh                     Builds Sotto.app, with its icon, and signs it
Sources/
  SottoCore/                 Logic with no AppKit dependency, all unit tested
    Transcriber/             The Transcriber protocol, its errors, and the Deepgram client
    Cleaner/                 The Cleaner protocol, its cursor context and errors, and the Anthropic client with its prompt
    FnTap/                   FnTap, which recognizes a standalone Fn tap
    Waveform/                Bar heights and microphone level smoothing
  Sotto/                     The app, which is AppKit and SwiftUI around SottoCore
    App/                     Entry point, wiring, main menu
    Dictation/               Dictation (the state machine), Recorder, and its error
    Input/                   Keyboard (Fn and Escape), Target (focus), Reader (text near the cursor), and Paster
    Overlay/                 Overlay (the panel) and Pill (the views, their model, and the design tokens)
    Settings/                Saved settings, permissions, open at login, and the Settings window
Tests/
  SottoCoreTests/            Swift Testing suites, in the same folders as SottoCore, with the shared NetworkTests at the top
  SottoTests/                Swift Testing suites, in the same folders as Sotto
```

## Flow

1. `Keyboard` sees a standalone Fn tap through `FnTap` and calls `Dictation.toggle()`.
2. `Dictation` checks `SettingsStore` and `Permissions`, captures the focused `Target`, starts the `Recorder`, and enters the recording phase, which shows the live bars.
3. The second tap stops the recording and sends it to the `Transcriber`, which is `Deepgram`. It returns the words as spoken.
4. With an Anthropic key saved, `Reader` reads the app, window title, and text around the cursor, and the `Cleaner`, which is `Anthropic`, cleans the transcript. If that fails, the dictation fails.
5. `Paster` pastes the text into the captured input if it still has focus, or leaves it on the clipboard.
6. `Dictation` rests on how it ended, which is pasted, copied, cancelled, or failed, until the next tap.

`Dictation.Phase` is the only state machine. `Dictation` holds one `phase`, and every change to it goes to `Overlay`, so the pill is drawn from the phase and nothing else.

Escape, seen by `Keyboard`, calls `Dictation.cancel()`, which does nothing once pasting has begun.

`AppDelegate` creates these parts and connects them. It holds no dictation logic.

## Commands

```sh
make test     # unit tests (Swift Testing, via swift test)
make lint     # swift-format, configured in .swift-format
make run      # rebuild, quit the running copy, open the new one
```

After every rebuild, macOS asks for the login password the first time Sotto reads its API keys, because an ad hoc signed build can only read Keychain items it saved itself. Choose Always Allow.

Run `make test` and `make lint` before finishing any change. Command Line Tools are enough; Xcode isn't needed.

## Conventions

- **Put logic in SottoCore.** If something can be decided without AppKit, such as parsing, recognizing a gesture, or computing heights, it belongs in `SottoCore` with tests. Keep the `Sotto` target as thin glue.
- **Depend on protocols at service boundaries.** `Dictation` takes any `Transcriber` and any `Cleaner`, so tests and other services can replace Deepgram and Anthropic. Route anything else it needs from the Mac through `Dictation.Mac`, so its tests can replace the microphone, the input, and the clipboard.
- **Write user-facing text plainly.** Error descriptions say what failed, in words a non-developer understands. They appear in the pill, so keep them to a few words, such as "Deepgram failed.". Log the details instead.
- **Mirror the source folders in the tests.** Each `SottoCore` file is tested by a file of the same name plus `Tests` in the same folder of `SottoCoreTests`, each `Sotto` file likewise in `SottoTests`, and no other folders exist. A file that only declares a protocol, or whose only work is on the real Mac, such as starting the app, reading the Keychain, or opening a window, has no test file. The shared `NetworkTests` sits at the top of `SottoCoreTests`.
- **Keep tests off the real Mac.** A test never records from the microphone, reads or writes the Keychain or the general clipboard, reads another app through Accessibility, posts a key press, or shows a window. Use a fake, a pasteboard from `NSPasteboard.withUniqueName()`, or an event that is made but never posted. Use `@Suite` and `@Test` with sentence-style names, and parameterized tests for tables of cases. `NetworkTests.Stub` answers requests in place of the network and keeps static state, so declare every suite that uses it in an extension of `NetworkTests`, which runs them one at a time.
- **Name things in one word where one word is enough.** The folder and the protocol already give the context, so write `Cleaner`, `Deepgram`, `Paster`, and `Pill`, and name functions with one verb, such as `clean`, `toggle`, and `cancel`. Add a second word only to tell two things apart, or to avoid one of Apple's names, as in `SettingsStore`.
- **Name a folder after its main type.** `Cleaner/` holds `Cleaner`, its error, and the client that conforms to it. An error type is named after what throws it, such as `CleanerError` and `RecorderError`, and has its own file.
- **Keep a small type in the file that uses it.** A type used by one file is nested in that file's type, such as `Anthropic.Request` and `Deepgram.Response`, and a few small views can share a file, as in `Pill.swift`. Give a type its own file only when several files use it.
- **Keep one state machine.** Add a case to `Dictation.Phase` rather than a second enum or a flag that has to be kept in step with it.
- **Format** with 4-space indentation and 120-column lines. Run `make format` if lint complains.

## Documentation

These rules cover `Sources`, `Tests`, and `scripts`. Test helpers and fakes follow them too. Match `Sources/SottoCore/Cleaner/Anthropic.swift` and `Sources/Sotto/Input/Paster.swift`.

### Types

- No documentation comments on structs, classes, enums, protocols, extensions, or type aliases, and none on their stored properties, enum cases, or protocol requirements. Their names already say what they are.
- Put a type's contract in the documentation of the function that implements it. A protocol's contract goes on the function that conforms to it, such as `Anthropic.clean`.

### Functions

```swift
/// Pastes the text if it is still safe to, and otherwise copies it.
///
/// The steps are:
///  1. Give the user up to a second and a half to let go of any modifier keys.
///  2. Put the text on the clipboard, keeping a copy of what was there.
///  3. Press Command-V if Sotto has Accessibility and the original input still has focus.
///  4. Restore the previous clipboard, unless the user copied something new meanwhile.
///
/// - Parameters:
///   - text: the transcript
///   - target: the input captured when recording started, or nil if there was none
/// - Returns: whether the text was pasted or left on the clipboard
/// - Throws: CancellationError if the dictation is cancelled before the text is placed
```

- Functions, initializers, and computed properties all count as functions here.
- Start with a summary. Add a numbered "The steps are:" list and extra paragraphs only when they help.
- Document every named parameter and every result, however trivial the function, with initializers, computed properties, and fakes included.
- Use this order: summary, optional steps, then `- Parameters:`, `- Returns:`, and `- Throws:`. Always use the `- Parameters:` list, even for one parameter.
- Write each parameter as `///   - name: description`, and each `- Returns:` and `- Throws:` on one line, with no full stop. Shorten the wording instead of wrapping it.
- Name a parameter you don't use `_`, as in `applicationWillTerminate(_: Notification)`, and leave it out of the list. Drop a section that would be empty. A fake that always succeeds still says `- Returns: true, always`.
- A function with no named parameters and no results gets a one-line documentation comment, such as `reset()`. So do `deinit` and an `init()` without parameters.
- Initializers with parameters get full documentation. No file header comments.
- Describe endpoints in words and name their fields. Never paste example request payloads.
- `main` and `@Test` functions get no documentation.

### Imports

```swift
// Apple
import AppKit
import SwiftUI
import os

// Internal
import SottoCore
```

```swift
// Apple
import Foundation

// Internal
@testable import SottoCore

// Testing
import Testing
```

- Group imports by where they come from, with a blank line between groups.
- Label every group with a one- or two-word Title Case comment and no full stop, even a group with a single import.
- Apple's frameworks, such as Foundation, AppKit, SwiftUI, and `os`, go under `// Apple`.
- Sotto's own modules go under `// Internal`, including `@testable import SottoCore`.
- Name a package group after its library, such as `// Testing` or `// SwiftPM`.
- Order the groups as Apple, internal, then libraries, and sort the imports within a group alphabetically.
- `OrderedImports` is off in `.swift-format`, because that rule would merge the groups.

### Comments

- Add a short step comment only where the code isn't easy to read on its own. Skip it when the code already says what it does.
- Step comments are one line, start with a verb, are capitalised, and have no full stop, such as `// Leave the text on the clipboard unless pasting is safe`. Never write multi-line or noun-first step comments, and never join two thoughts with a colon or a semicolon.
- No trailing comments at the end of a line of code, and no `// MARK:` dividers.
- Each type declares its constants first, under a single `// Constants` label, test files included. A script declares them right after its imports.
- `// Constants` labels only `static let` and top-level `let` declarations. Each `static var` or top-level `var` gets its own one- or two-word Title Case label with no full stop, such as `// Requests`.
- A shell script opens with one line saying what it does, and never a multi-line header.
- Put a TODO on the line above its constant, such as `// TODO: Delete when Corbyn AI is live`.

## Rules

- **The bundle identifier stays `sotto`** (in `Resources/Info.plist`). macOS ties the Microphone and Accessibility permissions to it, so changing it makes the user grant everything again.
- **Paste only into the input that had focus when recording started.** When in doubt, copy instead.
- **Only ever press Command-V.** Never press Return, never send, and never activate another app.
- **Restore the user's clipboard after pasting,** unless they copied something new in the meantime.
- **Never retry a Deepgram or Anthropic request.** Either may already have billed it.
- **Paste only text Claude cleaned, when an Anthropic key is saved.** If the cleanup fails, takes more than 15 seconds, or doesn't pass `Anthropic.correction`, fail the dictation rather than paste the raw transcript.
- **Never read a password field, and send only text near the cursor.** `Reader` skips secure text fields, and `Context` limits how much text is kept.
- **Never swallow a key.** Fn and Escape are only watched, and every event passes through to the app in front.
- **Never cancel once pasting has begun.** Escape is ignored from the moment the text is handed to `Paster`.
- **Never let the overlay take focus or clicks.** It must not disturb the input Sotto pastes into.
- **Keep the API keys in the Keychain.** `SettingsStore` stores both in one item, so a rebuild prompts once. Never write a key to the preferences file or a log.
- **Keep audio and text out of logs and files.** The temporary recording is deleted as soon as it's read. Logs may give timings and error reasons, never what was said or what was on screen.

## Checks

Sotto has no UI tests. To check a SwiftUI change without screen recording, render the view offscreen: host it in an `NSHostingView` inside a borderless window, then use `bitmapImageRepForCachingDisplay` and `cacheDisplay` inside `performAsCurrentDrawingAppearance`, once for light and once for dark appearance.

Pressing Command-V has no automated check. After changing `Paster`, dictate into another app by hand, and confirm that the text arrives and the clipboard still holds what it held before.

# Sotto

A small dictation app for the Mac. Tap **Fn**, speak, and tap **Fn** again. Your words are pasted where you were typing.

- [Deepgram](https://deepgram.com) turns your speech into text.
- [Claude](https://platform.claude.com) cleans it up, if you add an Anthropic key.
- Escape cancels.

## Setup

You need macOS 13 or later, Apple's Command Line Tools (`xcode-select --install`), and a [Deepgram API key](https://console.deepgram.com/).

```sh
make build
open Sotto.app
```

Then, in Sotto's window:

1. Paste your Deepgram key, and an Anthropic key if you want Claude.
2. Allow Microphone and Accessibility.
3. Set "Press 🌐 key to" to "Do Nothing".
4. Click Save.

## Notes

- If Sotto can't paste safely, it copies the text for you to paste with ⌘V.
- Your keys are stored in the macOS Keychain.
- Audio goes straight to Deepgram.
- With an Anthropic key, the transcript and the text near your cursor go to Anthropic.
- Nothing is saved, and password fields are never read.

## Development

```sh
make run     # Build and run Sotto
make test    # Run the unit tests
make lint    # Check formatting
```

After `make run`, macOS asks for your login password once so the new build can read your keys. Choose **Always Allow**.

Sotto has no third-party dependencies, only Apple's frameworks.

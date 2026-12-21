# Sotto

A dictation application for the Mac. Tap **Fn**, speak, and tap **Fn** again.

- [Deepgram](https://deepgram.com) turns your speech into text.
- [Claude](https://platform.claude.com) cleans it up, if you add an Anthropic key.
- Escape cancels.

## Setup

You need macOS 13 or later, Apple's Command Line Tools (`xcode-select --install`), and a [Deepgram API key](https://console.deepgram.com/).

```sh
make build
open Sotto.app
```

Then, in Sotto:

1. Paste your Deepgram key, and an Anthropic key if you want Claude.
2. Allow Microphone and Accessibility.
3. Set "Press 🌐 key to" to "Do Nothing".
4. Click Save.

## Notes

- If Sotto can't paste safely, it copies the text for you to paste with ⌘V.
- Your keys are stored in the macOS Keychain.
- Audio goes straight to Deepgram.
- The transcript, text near your cursor, application, and application's window go to Anthropic.
- Nothing is saved, and password fields are never read.

## Development

```sh
make run     # Build and run Sotto
make test    # Run the unit tests
make lint    # Check formatting
```

macOS asks for your password so the new build can read your keys. Choose **Always Allow**.

Sotto has no third-party dependencies, only Apple's frameworks.

## Evaluation

`Evals/` measures how well Claude models clean up dictation. It's a separate TypeScript project on the Anthropic SDK, and it sends the same prompt as Sotto.

Each of the 50 cases in `Evals/cases` is an invented transcript, sometimes with the application, the application's window, and the text around the cursor, and the one answer Sotto should paste. Each model is measured two ways:

- **Normalized Exact Match:** the share of cases where the output equals the answer. Commas and line breaks are ignored, and so are a few equivalent styles, such as curly quotes, "15th" for "15", and "3 PM" for "3 pm".
- **Median Latency:** the middle request time across all cases.

```sh
make eval                              # Run every model, which bills your Anthropic account
make eval MODELS="claude-sonnet-5-5"   # Run only the models named
npm --prefix Evals test                # Run the eval's own unit tests
```

The eval needs Node 24.2 or later, and Anthropic credentials from `ant auth login` or `ANTHROPIC_API_KEY`. Each run is saved in `Evals/results`.

### Results

The mean of three runs on December 21, 2026. Pasting each transcript unchanged scores 8%.

| Model | Thinking off | Thinking on |
| --- | --- | --- |
| Claude Opus 5 | 99.3%, 1394 ms | 98.7%, 1056 ms |
| Claude Opus 4.8 | 100%, 1142 ms | 98.7%, 1205 ms |
| Claude Opus 4.7 | 97.3%, 893 ms | 100%, 1032 ms |
| Claude Opus 4.6 | 95.3%, 1786 ms | 96.0%, 1815 ms |
| Claude Sonnet 5.5 | 97.3%, 1315 ms | 98.7%, 778 ms |
| Claude Sonnet 5 | 98.0%, 805 ms | 96.7%, 931 ms |
| Claude Sonnet 4.6 | 96.0%, 1145 ms | 94.0%, 1333 ms |
| Claude Haiku 5.5 | 83.3%, 697 ms | 90.7%, 778 ms |
| Claude Haiku 4.5 | 88.0%, 683 ms | 88.7%, 3119 ms |

### Graphs

![Graph 1](Resources/graph-1.webp)

![Graph 2](Resources/graph-2.webp)

Sotto uses Claude Sonnet 5.5 with thinking on.

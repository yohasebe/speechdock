<p align="center">
  <img src="assets/social-preview.png" alt="SpeechDock - Listen and speak, from anywhere on your Mac" width="640">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/status-beta-orange" alt="Beta">
  <img src="https://img.shields.io/badge/macOS-14%2B-blue" alt="macOS 14+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-blue" alt="License"></a>
  <a href="https://github.com/yohasebe/speechdock/releases"><img src="https://img.shields.io/github/v/release/yohasebe/speechdock" alt="Release"></a>
  <img src="https://img.shields.io/badge/homebrew-tap-brown" alt="Homebrew">
</p>

## What is SpeechDock?

**Transcription**: SpeechDock turns speech into text as it is spoken. The audio can come from a microphone, from everything your Mac plays, or from one app.

**Speech**: SpeechDock reads text aloud: text you select in another app, type or paste into its panel, or pick from a region of the screen.

**Subtitles and translation**: The transcription can be shown as subtitles on the screen and translated into up to 25 languages, on the Mac or with a cloud provider.

**In the menu bar**: SpeechDock runs from the menu bar and from shortcuts that work in any app. It works without API keys; cloud providers are optional.

<p align="center">
  <img src="docs/images/stt-panel.svg" alt="Transcription panel" width="720">
  <img src="docs/images/tts-panel.svg" alt="Speech panel" width="720">
</p>

English | [日本語](README_ja.md)

## Install

SpeechDock needs macOS 14 (Sonoma) or later and an Apple Silicon Mac.

```bash
brew tap yohasebe/speechdock
brew install --cask speechdock
```

Update with `brew upgrade --cask speechdock`. You can also download the `.dmg` from the [Releases](https://github.com/yohasebe/SpeechDock/releases) page, open it, and drag SpeechDock to your Applications folder.

## First Steps

Start SpeechDock from Applications. Its icon appears in the menu bar. No API key is needed; the first time a language is used, macOS may download its model.

**Transcribe speech**

1. Press `Ctrl + Option + R` to open the transcription panel.
2. Press `Cmd + R` to record. If SpeechDock opens its permission setup, allow the microphone there, click **Done**, go back to the transcription panel and press `Cmd + R` again. The details are in [First Steps](https://yohasebe.github.io/speechdock/basics.html#first-steps).
3. Speak when the panel shows **Speak now**.
4. Press `Cmd + S` to stop. The text stays in the panel, where you can edit, copy, translate or save it.

**Read text aloud**

1. Press `Ctrl + Option + T` to open the speech panel.
2. Type or paste text, then press `Cmd + Return`.

**Find a command**

Press `Ctrl + Option + /` in any app. The command palette lists the main commands, each with one key.

## What You Can Do

| To | Use | Guide |
|----|-----|-------|
| Transcribe a microphone, everything your Mac plays, or one app | `Ctrl + Option + R` | [Transcription](https://yohasebe.github.io/speechdock/basics.html#transcription) |
| Dictate into another app with the floating mic | `Ctrl + Option + M` | [Floating Mic](https://yohasebe.github.io/speechdock/basics.html#floating-mic) |
| Show the transcription as subtitles, with translation | `Ctrl + Option + S` shows the subtitles; record and translate with the buttons on them | [Subtitles](https://yohasebe.github.io/speechdock/basics.html#subtitles) |
| Transcribe an audio file | **Transcribe Audio File...** in the menu | [Audio File Transcription](https://yohasebe.github.io/speechdock/advanced.html#audio-file-transcription) |
| Read aloud text you select, type or paste | `Ctrl + Option + T` | [Speech](https://yohasebe.github.io/speechdock/basics.html#speech) |
| Read aloud text on the screen | `Ctrl + Option + Shift + O`, drag over the text, then **Speak** | [Speak Text on Screen](https://yohasebe.github.io/speechdock/basics.html#speak-text-on-screen) |
| Translate the text in a panel | The translate button in the panel | [Translation](https://yohasebe.github.io/speechdock/basics.html#translation) |
| Run SpeechDock from scripts | AppleScript | [AppleScript](https://yohasebe.github.io/speechdock/applescript.html) |

The shortcuts can be changed in **Settings** > **Shortcuts**. The shortcuts inside the panels are listed in [Keyboard Shortcuts](https://yohasebe.github.io/speechdock/basics.html#keyboard-shortcuts).

## Providers

macOS speech recognition and synthesis need no API key. A cloud provider can be used after its key is added in **Settings** > **API Keys**; see [API Key Setup](https://yohasebe.github.io/speechdock/advanced.html#api-key-setup).

| Provider | Real-time transcription | Speech | Translation |
|----------|---------------|--------|-------------|
| **macOS** | System recognition (SpeechAnalyzer on macOS 26 or later) | System voices | On the Mac (macOS 26 or later) |
| **OpenAI** | GPT Realtime Whisper, GPT Live Transcribe, GPT Transcribe | GPT Audio 1.5 | GPT-5.4 Mini, GPT-6 Luna |
| **Google Gemini** | Gemini 3.5 Transcribe Live, Gemini 3.8 Live | Gemini 3.8 Flash TTS, Gemini 3.8 Flash-Lite TTS | Gemini 3.5 Flash Lite, Gemini 3.1 Pro |
| **ElevenLabs** | Scribe v3 Live | Eleven v3, Eleven Flash v2.5 | — |
| **Grok** | Grok STT | Grok TTS | Grok 4.20 Fast, Grok 4.7 |

## Permissions

Every permission is optional and needed only for the features that use it.

| Permission | Used for |
|------------|----------|
| **Microphone** | Recording speech from a microphone |
| **System & App Protection Override** (**Accessibility** before macOS 27.3) | Reading the text selected in another app and pasting text into other apps |
| **Screen Recording** | Transcribing system or app audio, reading text on the screen, and window thumbnails |

SpeechDock shows them once at first launch and again in **Settings** > **General**. Details are in [Permissions](https://yohasebe.github.io/speechdock/basics.html#permissions).

## Where Audio and Text Go

- **macOS**: Speech and translation run on the Mac. Speech recognition runs on the Mac on macOS 26 or later; on macOS 14 and 15, and when file transcription falls back to the system recognizer, macOS may send audio to Apple's servers
- **Cloud providers**: Audio to transcribe and text to read aloud or translate are sent to the provider you chose (OpenAI, Google, ElevenLabs or xAI) and handled under its privacy policy
- **API keys**: Stored in the macOS Keychain and sent only to their own provider
- **No telemetry**: SpeechDock does not collect or transmit usage data

## Guides

| Page | Contents |
|------|----------|
| **[Home](https://yohasebe.github.io/speechdock/)** | Overview |
| **[Basic Features](https://yohasebe.github.io/speechdock/basics.html)** | Transcription, speech, subtitles, the floating mic, translation, shortcuts, settings, troubleshooting |
| **[Advanced Features](https://yohasebe.github.io/speechdock/advanced.html)** | Cloud providers, API keys, 1Password references, file transcription, subtitle translation |
| **[AppleScript](https://yohasebe.github.io/speechdock/applescript.html)** | Commands, properties, examples, error codes |

<p align="center">
  <img src="docs/images/architecture.png" alt="SpeechDock Architecture" width="720">
</p>

## License

Apache License 2.0 - see [LICENSE](LICENSE) for details.

## Author

Yoichiro Hasebe

## Support the Project

SpeechDock is free and open source. If you find it useful, please consider supporting its development:

- [GitHub Sponsors](https://github.com/sponsors/yohasebe)
- [Buy Me a Coffee](https://buymeacoffee.com/yohasebe)
- [Ko-fi](https://ko-fi.com/yohasebe)

## Contributing

Contributions are welcome. Open an issue or a pull request on GitHub; see [CONTRIBUTING.md](CONTRIBUTING.md).

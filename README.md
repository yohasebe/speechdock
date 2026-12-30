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

**Transcription** — SpeechDock turns speech into text as it is spoken. The audio can come from a microphone, from everything your Mac plays, or from one app.

**Speech** — SpeechDock reads text aloud: text you select in another app, type or paste into its panel, or pick from a region of the screen.

**Subtitles and translation** — The transcription can be shown as subtitles on the screen and translated into up to 25 languages, on the Mac or with a cloud provider.

**In the menu bar** — SpeechDock runs from the menu bar and from shortcuts that work in any app. It works without API keys; cloud providers are optional.

<p align="center">
  <img src="docs/images/stt-panel.svg" alt="Transcription panel" width="720">
  <img src="docs/images/tts-panel.svg" alt="Speech panel" width="720">
</p>

English | [日本語](README_ja.md)

## Architecture

<p align="center">
  <img src="docs/images/architecture.png" alt="SpeechDock Architecture" width="720">
</p>

## Documentation

| Page | Description |
|------|-------------|
| **[Home](https://yohasebe.github.io/speechdock/)** | Overview and getting started |
| **[Basic Features](https://yohasebe.github.io/speechdock/basics.html)** | macOS native STT/TTS, OCR, subtitles, shortcuts |
| **[Advanced Features](https://yohasebe.github.io/speechdock/advanced.html)** | Cloud providers, API keys, file transcription, translation |
| **[AppleScript](https://yohasebe.github.io/speechdock/applescript.html)** | Scripting commands, properties, examples, error codes |

## Features

### Speech-to-Text (STT)

Convert speech to text using:

| Provider | Models | API Key |
|----------|--------|---------|
| **macOS Native** | System Default (SpeechAnalyzer on macOS 26+) | Not required |
| **OpenAI** | GPT Realtime Whisper, GPT Live Transcribe, GPT Transcribe | Required |
| **Google Gemini** | Gemini 3.5 Transcribe Live, Gemini 3.8 Live | Required |
| **ElevenLabs** | Scribe v3 Live | Required |
| **Grok** | Grok STT | Required |

On macOS 26 or later, the macOS provider uses SpeechAnalyzer for real-time transcription, which has no time limit.

### Text-to-Speech (TTS)

Convert text to speech using:

| Provider | Models | API Key |
|----------|--------|---------|
| **macOS Native** | System Default | Not required |
| **OpenAI** | GPT Audio 1.5 | Required |
| **Google Gemini** | Gemini 3.8 Flash TTS (default), Gemini 3.8 Flash-Lite TTS | Required |
| **ElevenLabs** | Eleven v3, Flash v2.5 | Required |
| **Grok** | Grok TTS — 26 voices, 25+ languages | Required |

The speed is set from 0.5x to 2.0x. With cloud providers it applies to playback, and saved audio keeps its original speed; with macOS it is also in the saved audio.

**Voice tags**: Gemini 3.8, Grok TTS, and ElevenLabs v3 accept inline tags like `[whispers]`, `[laughs]`, `[excited]`, and (for Grok) wrapping tags like `<whisper>...</whisper>`, `<slow>...</slow>`. Paste or type tags directly into the speech panel; **Voice Tags for Expression** in the panel's "…" menu opens each provider's list of tags.

### OCR to Speech

Capture text from any region of your screen and convert it to speech:

1. Press the OCR hotkey (`Ctrl + Option + Shift + O` by default)
2. Drag to select the region containing text
3. Recognized text appears in the speech panel for editing
4. Press Speak to read the text aloud

Uses macOS Vision Framework for text recognition. Requires Screen Recording permission.

### Subtitles

Display real-time transcription as subtitles overlay during recording:

- **On-screen subtitles** - Show transcription as floating subtitles anywhere on screen
- **Record and Stop** - Start and stop a recording with the button at the top left
- **Real-time translation** - Optionally translate subtitles as you speak
- **Customizable appearance** - Adjust font size, opacity, position (top/bottom), and max lines
- **Draggable position** - Use the top handle to drag subtitles to any location on screen
- **Auto-hide panel** - Optionally hide the transcription panel while subtitles are shown

Turn them on with `Ctrl + Option + S`, in the menu bar menu, or in the transcription panel's "…" menu.

### Audio Sources

- **Microphone** - Record from any connected microphone with device selection
- **System Audio** - Capture all audio output from your Mac
- **App Audio** - Capture audio from a specific application

### Quick Transcription

A floating microphone button for dictating into another app without opening the transcription panel:

1. Choose **Show Floating Mic** in the menu bar menu
2. Click the button or press `Ctrl + Option + M` to start recording
3. Speak — real-time transcription appears in a floating HUD
4. Click again or press `Ctrl + Option + M` to stop
5. SpeechDock tries to paste the text into the app you were using, which needs permission to control that app. If it says the text was copied instead, look at the field and paste it yourself only if the text is not there

The button can be dragged anywhere on screen, and its position is saved.

### Additional Features

- Command palette (`Ctrl + Option + /`) that runs every main feature with one key
- Global keyboard shortcuts for STT and TTS
- Customizable panel shortcuts with modifier key support
- Panel windows for real-time transcription with paste target selection
- Panel windows for TTS with text editing
- Panels stay in front of other apps while in use, always, or never
- Audio output device selection for TTS
- Save synthesized audio to a file in the format it was generated in; the AppleScript `save audio` command can choose another format
- Language selection for STT and TTS
- Speed control for TTS playback
- Voice and model selection per provider
- VAD (Voice Activity Detection) auto-stop for hands-free recording
- Text replacement rules for STT output correction
- Translation (macOS on-device or cloud LLMs)
- Transcription history on your Mac, with the number to keep chosen in Settings
- Drop text files onto the speech panel (.txt, .md, .text, .rtf; up to 1 MB). UTF-8 text or RTF contents are inserted at the drop position and can be undone with Cmd + Z.
- Real-time character and word count display
- Automatic WebSocket reconnection with exponential backoff
- [AppleScript support](docs/applescript.md) for automation
- File transcription appends to the text already in the panel
- Settings show shortcuts that could not be registered or are used twice
- Automatic updates via Sparkle
- Launch at login option

## Requirements

- macOS 14.0 (Sonoma) or later
- Apple Silicon Mac (M1/M2/M3/M4)
- API keys for cloud providers are **optional** (required only if using OpenAI, Google Gemini, ElevenLabs, or Grok)

## Installation

### Homebrew (Recommended)

```bash
brew tap yohasebe/speechdock
brew install --cask speechdock
```

To update to the latest version:

```bash
brew upgrade --cask speechdock
```

### Manual Download

1. Download the latest `.dmg` file from the [Releases](https://github.com/yohasebe/SpeechDock/releases) page
2. Open the DMG file
3. Drag SpeechDock to your Applications folder
4. Launch SpeechDock from Applications

## Setup

### API Keys

To use cloud providers, you need to configure API keys:

1. Open **Settings** > **API Keys**
2. Click **Add Key...** beside a provider and enter its key:
   - **OpenAI**: [OpenAI Platform](https://platform.openai.com/api-keys)
   - **Google Gemini**: [Google AI Studio](https://aistudio.google.com/apikey)
   - **ElevenLabs**: [ElevenLabs Settings](https://elevenlabs.io/app/settings/api-keys)
   - **Grok (xAI)**: [xAI Console](https://console.x.ai/)

API keys are stored in the macOS Keychain. **Check** and **Save** send the key to its provider to verify it. The field also accepts a 1Password reference (`op://vault/item/field`), read with the 1Password CLI; see [Advanced Features](https://yohasebe.github.io/speechdock/advanced.html#op-references). Environment variables work too (`OPENAI_API_KEY`, `GEMINI_API_KEY`, `ELEVENLABS_API_KEY`, `XAI_API_KEY`; the older `GROK_API_KEY` is still accepted); a variable that is set is used instead of a key saved in Settings.

When the saved translation provider cannot be used, the panel and subtitles use another available provider. The translate button names it, and its menu gives the reason, such as “API key not set.” Your saved preference is retained.

### Permissions

Every permission is optional and needed only for the features that use it. Without System & App Protection Override you can still dictate, copy and paste text yourself, and read aloud text you type or paste. Text to speech does not require microphone access.

| Permission | Used for |
|------------|----------|
| **Microphone** | Recording speech from a microphone |
| **System & App Protection Override** (**Accessibility** before macOS 27.3) | Capturing selected text and inserting text into other apps |
| **Screen Recording** | System/App Audio capture, OCR, and window thumbnails |

SpeechDock shows these permissions once at first launch; you can click **Done** without granting any. Review them later in **Settings** > **General**. When you start a feature that needs missing access, SpeechDock explains what to allow; for inserting text it does so once per launch and leaves the text on the clipboard. The setup shows microphone access as not requested, denied, restricted, or granted. The other permissions show whether access is available; macOS does not expose their denial history. From macOS 27.3 you can allow SpeechDock to control all apps or only chosen ones; if you allowed only chosen ones, macOS asks when you insert text into another app or read its selection, and inserted text stays on the clipboard. If Screen Recording is enabled in **System Settings > Privacy & Security** but remains unavailable, restart SpeechDock.

SpeechDock stays in the Dock while a transcription or speech panel, Settings, or permission setup is open, and returns to menu-bar-only mode when all of these windows close. Subtitles, the floating mic, and other helper displays do not keep it in the Dock.

## Usage

### Keyboard Shortcuts

| Action | Default Shortcut |
|--------|------------------|
| Transcription | `Ctrl + Option + R` |
| Speak Selected Text | `Ctrl + Option + T` |
| Speak Text on Screen | `Ctrl + Option + Shift + O` |
| Subtitles | `Ctrl + Option + S` |
| Record with Floating Mic | `Ctrl + Option + M` |
| Command Palette | `Ctrl + Option + /` |

Shortcuts can be customized in **Settings** > **Shortcuts**.

### Transcription Panel

| Action | Default Shortcut |
|--------|------------------|
| Record | `Cmd + R` |
| Stop Recording | `Cmd + S` |
| Paste Text | `Cmd + Return` |
| Select Target | `Cmd + Shift + Return` |
| Save Text | `Cmd + Shift + S` |
| Cancel | `Cmd + .` |

### Speech Panel

| Action | Default Shortcut |
|--------|------------------|
| Speak | `Cmd + Return` |
| Stop | `Cmd + .` |
| Save Audio | `Cmd + S` |

### Menu Bar

Click the SpeechDock icon in the menu bar for:

- **Transcription**, **Record with Floating Mic**, **Transcribe Audio File...** and **Transcription History**
- **Speak Selected Text** and **Speak Text on Screen...**
- **Subtitles** and **Show Floating Mic**, checked while they are on
- **Settings...**, **Check for Updates...** and **SpeechDock Help**

While SpeechDock is recording, the item that started the recording stops it. **Speak Selected Text** becomes **Stop Speaking** during speech.

## Configuration

### Settings

Open Settings with `Cmd + ,` or from the menu bar. It has these pages:

- **General**: Launch at login, when panels stay in front, text size, permissions
- **Transcription**: Provider, model, language, audio input, automatic stop, panel behavior, history
- **Speech**: Provider, model, voice, audio output, speed, panel behavior
- **Translation**: Provider, model, target language, subtitle translation
- **Subtitles**: On/off, position, lines, text size, opacity
- **Text Replacement**: Built-in patterns and custom rules
- **Shortcuts**: Shortcuts for any app and for the panels
- **API Keys**: Keys for cloud providers (optional)
- **About**: Version, links, support

### Panels in Front of Other Apps

Choose when a panel stays in front of other apps in **Settings** > **General** > **Keep in Front of Other Apps**:

- **While in Use**: During a transcription or speech, including paused speech
- **Always**: Whenever a panel is open
- **Never**: The panel behaves like any other macOS window

To bring back a panel behind other windows, click the Dock icon. For the transcription panel, its shortcut and the menu also work when nothing is being transcribed.

Only one panel can be open at a time. Opening one closes the other and keeps its unsaved text for the next time.

## Troubleshooting

### STT not working

1. Check that the microphone is allowed. On macOS 14 and 15, the macOS provider also needs **System Settings** > **Privacy & Security** > **Speech Recognition**
2. Verify API key is configured (for cloud providers)
3. Try macOS native provider to test basic functionality
4. For System/App Audio, check Screen Recording permission

### TTS not working

1. Verify API key is configured (for cloud providers)
2. Try macOS native provider to test
3. Check audio output is not muted
4. Try selecting a different output device

### Shortcuts not responding

1. If nothing opens, look in **Settings** > **Shortcuts** for a shortcut that could not be registered or is used twice
2. Choose another shortcut if another app uses the same one, or restore the defaults there
3. If the panel opens but the selected text is not read or the text is not pasted, allow System & App Protection Override (Accessibility before macOS 27.3)

### System Audio / App Audio not working

1. Grant Screen Recording permission in System Settings
2. For App Audio, ensure the target app is running
3. Refresh the app list from the audio source menu

### OCR not working

1. Grant Screen Recording permission in System Settings
2. Ensure the text in the selected region is clear and readable
3. Try selecting a larger region around the text

## Privacy & Security

- **API Keys**: Stored in the macOS Keychain and sent only to their own provider
- **macOS**: Speech and translation run on the Mac. Speech recognition runs on the Mac on macOS 26 or later; on macOS 14 and 15, and when file transcription falls back to the system recognizer, macOS may send audio to Apple's servers
- **Cloud Providers**: Audio to transcribe and text to read aloud or translate are sent to provider APIs (OpenAI, Google, ElevenLabs, Grok) for processing according to their privacy policies
- **No Telemetry**: SpeechDock does not collect or transmit usage data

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

---
layout: default
title: Basic Features
nav_order: 2
---

<p align="right"><a href="basics_ja.html">日本語</a></p>

# SpeechDock — Basic Features

SpeechDock is a menu bar app for transcription and speech on macOS. It uses the speech recognition and synthesis that macOS already has and makes them available in any app, from the menu bar and with shortcuts.

It works without API keys. The first time a language is used, macOS may download its model.

## Installation

1. Download the latest `.dmg` file from the [Releases](https://github.com/yohasebe/SpeechDock/releases) page
2. Open the DMG file and drag SpeechDock to your Applications folder
3. Launch SpeechDock from Applications

### Requirements

- macOS 14.0 (Sonoma) or later
- Apple Silicon Mac (M1/M2/M3/M4)

### Permissions

Every permission is optional and needed only for the features that use it. Without System & App Protection Override you can still dictate, copy and paste text yourself, and read aloud text you type or paste. Text to speech does not require microphone access.

| Permission | Used for |
|------------|----------|
| **Microphone** | Recording speech from a microphone |
| **System & App Protection Override** (**Accessibility** before macOS 27.3) | Capturing selected text and inserting text into other apps |
| **Screen Recording** | System/App Audio capture, OCR, and window thumbnails |

SpeechDock shows these permissions once at first launch; you can click **Done** without granting any. Review them later in **Settings** > **General**. When you start a feature that needs missing access, SpeechDock explains what to allow; for inserting text it does so once per launch and leaves the text on the clipboard. The setup shows microphone access as not requested, denied, restricted, or granted. The other permissions show whether access is available; macOS does not expose their denial history. From macOS 27.3 you can allow SpeechDock to control all apps or only chosen ones; if you allowed only chosen ones, macOS asks when you insert text into another app or read its selection, and inserted text stays on the clipboard. If Screen Recording is enabled in **System Settings > Privacy & Security** but remains unavailable, restart SpeechDock.

SpeechDock stays in the Dock while a transcription or speech panel, Settings, or permission setup is open, and returns to menu-bar-only mode when all of these windows close. Subtitles, the floating mic, and other helper displays do not keep it in the Dock.

## Speech-to-Text (STT)

<figure>
  <img src="images/stt-panel.svg" alt="Transcription Panel" style="max-width: 720px;">
  <figcaption>Transcription Panel — Real-time speech recognition with multiple audio sources</figcaption>
</figure>

Convert speech to text using the built-in macOS speech recognition engine. No API keys required.

- On macOS 14–15: Uses Apple's SFSpeechRecognizer, restarting recognition automatically
- On macOS 26+: Uses the SpeechAnalyzer framework, which has no time limit

If SpeechDock opens its permission setup when you start recording from a microphone, click **Allow...** next to Microphone; if you denied access before, click **Open System Settings...** and allow it there. Then start recording again. On macOS 14 and 15, the macOS provider also needs the Speech Recognition permission. Start speaking when the panel shows **Speak now**. On macOS 26 or later, the microphone is already on while the macOS provider prepares its language model.

### Audio Sources

| Source | Description | Requirement |
|--------|-------------|-------------|
| **Microphone** | Record from any connected microphone | Microphone permission |
| **System Audio** | Capture all audio output from your Mac | Screen Recording permission |
| **App Audio** | Capture audio from a specific application | Screen Recording permission |

### Transcription Panel

Open the transcription panel with the global hotkey (default: `Ctrl + Option + R`), or from the menu bar.

| Action | Shortcut |
|--------|----------|
| Record / Stop | `Cmd + R` / `Cmd + S` |
| Paste | `Cmd + Return` |
| Select Paste Target | `Cmd + Shift + Return` |
| Save Text | `Cmd + Shift + S` |
| Cancel | `Cmd + .` |

The paste button and its shortcuts appear once SpeechDock is allowed to control other apps. To allow it, choose **Allow Pasting into Other Apps...** from the "…" menu. Without it, copy the text with **Copy** (`Cmd + Shift + C`).

<figure>
  <img src="images/select-paste-target.svg" alt="Select Paste Target" style="max-width: 720px;">
  <figcaption>Select Paste Target — Choose which application receives the transcribed text</figcaption>
</figure>

**Auto-start Recording**: When enabled in Settings, the transcription panel starts recording immediately when opened.

### VAD (Voice Activity Detection)

Automatically stops recording when silence is detected:

- **Minimum recording time**: How long to record before VAD activates (default: 10 seconds)
- **Silence duration**: How long silence lasts before stopping (default: 3 seconds)

Configure in **Settings** > **Transcription**.

## Text-to-Speech (TTS)

<figure>
  <img src="images/tts-panel.svg" alt="Speech Panel" style="max-width: 720px;">
  <figcaption>Speech Panel — Text-to-speech with speed control and audio saving</figcaption>
</figure>

Convert text to speech using the built-in macOS speech synthesis. No API keys required.

### Speech Panel

Open the speech panel with the global hotkey (default: `Ctrl + Option + T`), or from the menu bar.

| Action | Shortcut |
|--------|----------|
| Speak / Stop | `Cmd + Return` / `Cmd + .` |
| Save Audio | `Cmd + S` |

**Input methods**:
- Type text directly in the panel
- Select text in another app or in the transcription panel, then press the TTS hotkey (auto-captures selected text)
- Use OCR to capture text from the screen

**Text files**: Drop a `.txt`, `.md`, `.text`, or `.rtf` file (up to 1 MB) onto the editor or panel margin. Its contents are inserted at the drop position, preserving existing text. Press `Cmd + Z` to undo. Plain text must be UTF-8; unreadable or unsupported files show an error and do not insert a path.

**Auto-speak**: When enabled, automatically starts speaking the captured text when the panel opens.

### Speed Control

Choose the speed at the top of the speech panel, or set any speed from 0.5x to 2.0x in **Settings** > **Speech**. Changes apply during playback.

### Save Audio

Save synthesized audio to a file by pressing `Cmd + S` or clicking **Save**. The file has the format the audio was generated in; to choose a format, use the AppleScript [`save audio`](applescript.md#save-audio) command.

## OCR to Speech

<figure>
  <img src="images/ocr-selection.svg" alt="OCR Selection" style="max-width: 720px;">
  <figcaption>OCR Selection — Drag to select a screen region for text recognition</figcaption>
</figure>

Capture text from any screen region and send it to the speech panel:

1. Press the OCR hotkey (default: `Ctrl + Option + Shift + O`)
2. Drag to select the region containing text
3. Recognized text appears in the speech panel
4. Edit if needed, then press Speak

Uses the macOS Vision Framework for text recognition.

## Subtitles

<figure>
  <img src="images/subtitle-overlay.svg" alt="Subtitle Overlay" style="max-width: 100%;">
  <figcaption>Subtitle Overlay — Real-time transcription displayed as floating subtitles</figcaption>
</figure>

Display real-time transcription as a floating subtitle overlay:

- **Floating subtitles** — Appears on top of all windows
- **Record and Stop** — Start and stop a recording with the button at the top left
- **Customizable** — Font size, opacity, max lines, position
- **Draggable** — Drag the top handle to move the overlay
- **Real-time translation** — Optionally translate subtitles as you speak

Turn them on with `Ctrl + Option + S`, in the menu bar menu, or in the transcription panel's "…" menu.

Subtitles show only the current recording session's transcription. Previous sessions are not displayed.

### Subtitle Translation

Enable real-time translation directly in the subtitle overlay:

1. Click the translate icon at the top of the subtitles
2. Choose the provider and the target language beside it
3. The translation appears below the original text

The subtitles and the panels share the provider and the target language.

## Quick Transcription

<figure>
  <img src="images/quick-transcription.svg" alt="Quick Transcription" style="max-width: 720px;">
  <figcaption>Quick Transcription — Clicking the button stops recording and pastes the transcribed text at the cursor</figcaption>
</figure>

A floating microphone button for dictating into another app without opening the transcription panel.

### How to Use

1. Choose **Show Floating Mic** in the menu bar menu
2. Click the button or press `Ctrl + Option + M` to start recording
3. Speak — real-time transcription appears in a floating HUD next to the button
4. Click again or press `Ctrl + Option + M` to stop
5. SpeechDock tries to paste the text into the app you were using, which needs permission to control that app. If it says the text was copied instead, look at the field and paste it yourself only if the text is not there

### Features

- **Floating button** — 48px round button, always visible on screen
- **Draggable** — Drag to any position; position is saved between sessions
- **Real-time HUD** — Shows transcription text as you speak
- **Paste** — When recording stops, SpeechDock tries to paste the text into the app you were using; if it shows that the text was copied instead, the text is on the clipboard
- **Context menu** — Right-click to switch STT provider or hide the button

### Button States

| State | Appearance |
|-------|------------|
| Idle | Mic icon |
| Pointer over it | Blue |
| Recording | Red with a stop icon |

The button tooltip shows the current shortcut and recording duration.

## Translation

<figure>
  <img src="images/translation-controls.svg" alt="Translation Controls" style="max-width: 720px;">
  <figcaption>A translated text, with Show Original to go back</figcaption>
</figure>

Translate transcribed or TTS text using macOS on-device translation (macOS 26+ required). No API keys needed; supports approximately 18 languages.

### How to Use

1. Enter or transcribe text in either panel
2. Choose the target language from the arrow beside the translate button
3. Click the button, which names the language, such as **Translate to 日本語**
4. Click **Show Original** to go back

The text needs 3 or more characters. Choosing a language does not translate by itself.

**TTS Language Sync**: When you translate text, the TTS language automatically switches to match the translation target. Reverting to the original restores the previous TTS language.

To translate with a cloud provider, see [Advanced Features](advanced.md#translation-with-external-providers).

## Text Replacement

Define rules to automatically correct or replace patterns in STT output or TTS input.

### Built-in Patterns

| Pattern | Example | Default Replacement |
|---------|---------|---------------------|
| URLs | `https://example.com` | " URL " |
| Email | `user@example.com` | " Email " |
| File Paths | `/path/to/file` | " Path " |

Each pattern can be toggled on/off with customizable replacement text.

### Custom Rules

Add your own regex-based replacement rules in **Settings** > **Text Replacement**. Rules can be exported/imported as JSON files.

In the speech panel, matched text is highlighted with an orange underline and tooltip.

## Keyboard Shortcuts

### Global Hotkeys

| Action | Default Shortcut |
|--------|------------------|
| Transcription | `Ctrl + Option + R` |
| Speak Selected Text | `Ctrl + Option + T` |
| Speak Text on Screen | `Ctrl + Option + Shift + O` |
| Subtitles | `Ctrl + Option + S` |
| Record with Floating Mic | `Ctrl + Option + M` |
| Command Palette | `Ctrl + Option + /` |

Customize in **Settings** > **Shortcuts**.

### Command Palette

Press `Ctrl + Option + /` in any app to open the command palette, then press the key of a command. The app you were using stays active, so its selected text and the place to paste into stay as they are.

<figure>
  <img src="images/command-palette.svg" alt="Command Palette" style="max-width: 480px;">
  <figcaption>Command Palette</figcaption>
</figure>

| Key | Command |
|-----|---------|
| `R` | Transcription |
| `M` | Record with Floating Mic |
| `F` | Transcribe Audio File |
| `H` | Transcription History: choose one with `1`–`9` or the arrow keys |
| `T` | Speak Selected Text |
| `P` | Pause or resume, while speaking |
| `O` | Speak Text on Screen |
| `S` | Subtitles on or off |
| `,` | Settings |

You can also choose with the arrow keys and press `Return`. While recording or speaking, the command that stops it comes first, so `Return` alone stops it. Speaking cannot be started during a transcription. `Esc` closes the palette, or goes back from the history and the shortcut list.

Press `?` in the palette to see all shortcuts:

<figure>
  <img src="images/shortcuts.svg" alt="Keyboard Shortcuts" style="max-width: 720px;">
  <figcaption>Keyboard Shortcuts</figcaption>
</figure>

### Panel Shortcuts

Panel shortcuts can be customized with modifier key support in **Settings** > **Shortcuts**.

## Panels in Front of Other Apps

Choose when a panel stays in front of other apps in **Settings** > **General** > **Keep in Front of Other Apps**:

- **While in Use** — During a transcription or speech, including paused speech
- **Always** — Whenever a panel is open
- **Never** — The panel behaves like any other macOS window

To bring back a panel behind other windows, click the Dock icon. For the transcription panel, its shortcut and the menu also work when nothing is being transcribed.

Only one panel can be open at a time. Opening one closes the other and keeps its unsaved text for the next time.

## Menu Bar

<figure>
  <img src="images/menu-bar.svg" alt="Menu Bar" style="max-width: 350px;">
  <figcaption>The menu bar menu</figcaption>
</figure>

Click the SpeechDock icon in the menu bar for:

- **Transcription**, **Record with Floating Mic**, **Transcribe Audio File...** and **Transcription History**
- **Speak Selected Text** and **Speak Text on Screen...**
- **Subtitles** and **Show Floating Mic**, checked while they are on
- **Settings...**, **Check for Updates...** and **SpeechDock Help**

While SpeechDock is recording, the item that started the recording stops it. **Speak Selected Text** becomes **Stop Speaking** during speech.

### Transcription History

The text of recordings made in the transcription panel is saved on your Mac when you stop, and listed by day under **Transcription History** in the menu. Dictation with the floating mic and transcribed files are not saved. Choosing an item shows its full text in the transcription panel; if the panel is open with other text, `Cmd + Z` brings that text back. **Settings** > **Transcription** sets how many are kept: none, 10, 25 (default), 50 or 100. **Clear History...** deletes them all.

## Settings

Open Settings with `Cmd + ,` or from the menu bar. It has these pages:

<figure>
  <img src="images/settings-general.svg" alt="General Settings" style="max-width: 720px;">
  <figcaption>General — Launch at login, when panels stay in front, text size, permissions</figcaption>
</figure>

<figure>
  <img src="images/settings-stt.svg" alt="Transcription Settings" style="max-width: 720px;">
  <figcaption>Transcription — Provider, model, language, audio input, automatic stop, panel behavior, history</figcaption>
</figure>

<figure>
  <img src="images/settings-tts.svg" alt="Speech Settings" style="max-width: 720px;">
  <figcaption>Speech — Provider, model, voice, audio output, speed, panel behavior</figcaption>
</figure>

<figure>
  <img src="images/settings-translation.svg" alt="Translation Settings" style="max-width: 720px;">
  <figcaption>Translation — Provider, model, target language, subtitle translation</figcaption>
</figure>

<figure>
  <img src="images/settings-subtitle.svg" alt="Subtitle Settings" style="max-width: 720px;">
  <figcaption>Subtitles — On/off, position, lines, text size, opacity</figcaption>
</figure>

<figure>
  <img src="images/settings-shortcuts.svg" alt="Shortcuts Settings" style="max-width: 720px;">
  <figcaption>Shortcuts — For any app and for the panels</figcaption>
</figure>

<figure>
  <img src="images/settings-text-replacement.svg" alt="Text Replacement Settings" style="max-width: 720px;">
  <figcaption>Text Replacement — Built-in patterns and custom rules</figcaption>
</figure>

For API key settings, see [Advanced Features](advanced.html).

## Privacy & Security

- **macOS**: Speech and translation run on the Mac. Speech recognition runs on the Mac on macOS 26 or later; on macOS 14 and 15, and when file transcription falls back to the system recognizer, macOS may send audio to Apple's servers.
- **API Keys**: Stored in macOS Keychain, never transmitted except to the respective provider.
- **No Telemetry**: SpeechDock does not collect or transmit usage data.

## Troubleshooting

### STT not working

1. Check that the microphone is allowed. On macOS 14 and 15, the macOS provider also needs **System Settings** > **Privacy & Security** > **Speech Recognition**
2. For System/App Audio, check Screen Recording permission
3. Try restarting the app

### TTS not working

1. Check audio output is not muted
2. Try selecting a different output device
3. Try restarting the app

### Shortcuts not responding

1. If nothing opens, look in **Settings** > **Shortcuts** for a shortcut that could not be registered or is used twice
2. Choose another shortcut if another app uses the same one, or restore the defaults there
3. If the panel opens but the selected text is not read or the text is not pasted, allow System & App Protection Override (Accessibility before macOS 27.3)

### OCR not working

1. Check Screen Recording permission is granted
2. Try selecting a larger region with clearer text
3. If it still fails after you allow Screen Recording, quit and reopen SpeechDock

---

**Previous**: [Home](index.md) | **Next**: [Advanced Features](advanced.md)

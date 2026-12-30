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

SpeechDock needs macOS 14 (Sonoma) or later and an Apple Silicon Mac.

```bash
brew tap yohasebe/speechdock
brew install --cask speechdock
```

You can also download the `.dmg` from the [Releases](https://github.com/yohasebe/SpeechDock/releases) page, open it, and drag SpeechDock to your Applications folder.

## Permissions

Every permission is optional and needed only for the features that use it. Without System & App Protection Override you can still dictate, copy and paste text yourself, and read aloud text you type or paste. Text to speech does not require microphone access.

| Permission | Used for |
|------------|----------|
| **Microphone** | Recording speech from a microphone |
| **System & App Protection Override** (**Accessibility** before macOS 27.3) | Capturing selected text and inserting text into other apps |
| **Screen Recording** | Transcribing system or app audio, reading text on the screen, and window thumbnails |

SpeechDock shows these permissions once at first launch; you can click **Done** without granting any. Review them later in **Settings** > **General**. When you start a feature that needs missing access, SpeechDock explains what to allow; for inserting text it does so once per launch and leaves the text on the clipboard. The setup shows microphone access as not requested, denied, restricted, or granted. The other permissions show whether access is available; macOS does not expose their denial history. From macOS 27.3 you can allow SpeechDock to control all apps or only chosen ones; if you allowed only chosen ones, macOS asks when you insert text into another app or read its selection, and inserted text stays on the clipboard. If Screen Recording is enabled in **System Settings > Privacy & Security** but remains unavailable, restart SpeechDock.

SpeechDock stays in the Dock while a transcription or speech panel, Settings, or permission setup is open, and returns to menu-bar-only mode when all of these windows close. Subtitles, the floating mic, and other helper displays do not keep it in the Dock.

## First Steps

Start SpeechDock from Applications. Its icon appears in the menu bar.

**Transcribe speech**

1. Press `Ctrl + Option + R` to open the transcription panel.
2. Press `Cmd + R` to record. If SpeechDock opens its permission setup, click **Allow...** next to Microphone; if you denied access before, click **Open System Settings...** and allow it there. Then click **Done**, go back to the transcription panel and press `Cmd + R` again.
3. Speak when the panel shows **Speak now**.
4. Press `Cmd + S` to stop. The text stays in the panel, where you can edit, copy, translate or save it.

**Read text aloud**

1. Press `Ctrl + Option + T` to open the speech panel.
2. Type or paste text, then press `Cmd + Return`.

**Find a command**

Press `Ctrl + Option + /` in any app. The [command palette](#command-palette) lists the main commands, each with one key.

## Transcription

<figure>
  <img src="images/stt-panel.svg" alt="Transcription Panel" style="max-width: 720px;">
  <figcaption>The transcription panel</figcaption>
</figure>

Speech is turned into text with the speech recognition of macOS. No API key is needed.

- On macOS 14–15: Uses Apple's SFSpeechRecognizer, restarting recognition automatically
- On macOS 26+: Uses the SpeechAnalyzer framework, which has no time limit

The steps of a first recording are in [First Steps](#first-steps). On macOS 14 and 15, the macOS provider also needs the Speech Recognition permission. Start speaking when the panel shows **Speak now**. On macOS 26 or later, the microphone is already on while the macOS provider prepares its language model.

### Audio Sources

| Source | Description | Requirement |
|--------|-------------|-------------|
| **Microphone** | Record from any connected microphone | Microphone permission |
| **System Audio** | Capture all audio output from your Mac | Screen Recording permission |
| **App Audio** | Capture audio from a specific application | Screen Recording permission |

### Transcription Panel

Open the transcription panel with `Ctrl + Option + R` or from the menu bar.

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
  <figcaption>Choosing the app that receives the text</figcaption>
</figure>

**Auto-start Recording**: When enabled in Settings, the transcription panel starts recording immediately when opened.

To stop a recording, click **Stop Recording** or press `Cmd + S`.

## Floating Mic

<figure>
  <img src="images/quick-transcription.svg" alt="Quick Transcription" style="max-width: 720px;">
  <figcaption>The floating mic. Clicking it again stops the recording</figcaption>
</figure>

A floating microphone button for dictating into another app without opening the transcription panel.

### How to Use

1. Press `Ctrl + Option + M`, or choose **Show Floating Mic** in the menu and click the button
2. Speak when the button turns red with a stop icon
3. The text appears beside the button as you speak
4. Click again or press `Ctrl + Option + M` to stop
5. SpeechDock tries to paste the text into the app you were using, which needs permission to control that app. If it says the text was copied instead, look at the field and paste it yourself only if the text is not there

### The Button

The button stays in front of other windows. Drag it anywhere; its position is kept. Right-click it to change the transcription provider or to hide it.

| State | Appearance |
|-------|------------|
| Idle | Mic icon |
| Pointer over it | Blue |
| Recording | Red with a stop icon |

The button tooltip shows the current shortcut and recording duration.

## Subtitles

<figure>
  <img src="images/subtitle-overlay.svg" alt="Subtitle Overlay" style="max-width: 100%;">
  <figcaption>Subtitles</figcaption>
</figure>

The transcription is shown as subtitles in front of all windows.

- Start and stop a recording with the button at the top left
- Drag the top handle to move the subtitles
- Set the text size, opacity, number of lines and position in **Settings** > **Subtitles**
- Translate the subtitles as you speak; see [Subtitle Translation](#subtitle-translation)

Turn them on with `Ctrl + Option + S`, in the menu bar menu, or in the transcription panel's "…" menu.

Subtitles show only the current recording session's transcription. Previous sessions are not displayed.

While subtitles are on, the transcription panel is hidden and comes back when you turn them off. To keep it, turn off **Settings** > **Subtitles** > **Hide the transcription panel meanwhile**.

### Subtitle Translation

To translate the subtitles:

1. Click the translate icon at the top of the subtitles to turn translation on. If the icon cannot be clicked, first choose a target language different from the transcription language beside it, then click the icon
2. Once translation is on, you can change the provider and the target language beside the icon
3. The translation replaces the original text. To see both, turn on **Settings** > **Translation** > **Show the original above the translation**

The subtitles and the panels share the provider and the target language.

## Speech

<figure>
  <img src="images/tts-panel.svg" alt="Speech Panel" style="max-width: 720px;">
  <figcaption>The speech panel</figcaption>
</figure>

Text is read aloud with the voices of macOS. No API key is needed.

### Speech Panel

Open the speech panel with `Ctrl + Option + T` or from the menu bar.

| Action | Shortcut |
|--------|----------|
| Speak / Stop | `Cmd + Return` / `Cmd + .` |
| Save Audio | `Cmd + S` |

**Input methods**:
- Type text directly in the panel
- Select text in another app or in the transcription panel, then press `Ctrl + Option + T`; the selection is put in the panel
- Read text on the screen with [Speak Text on Screen](#speak-text-on-screen)

**Text files**: Drop a `.txt`, `.md`, `.text`, or `.rtf` file (up to 1 MB) onto the editor or panel margin. Its contents are inserted at the drop position, preserving existing text. Press `Cmd + Z` to undo. Plain text must be UTF-8; unreadable or unsupported files show an error and do not insert a path.

**Auto-speak**: When enabled, automatically starts speaking the captured text when the panel opens.

### Speed Control

Choose the speed at the top of the speech panel, or set any speed from 0.5x to 2.0x in **Settings** > **Speech**. Changes apply during playback.

### Save Audio

Save synthesized audio to a file by pressing `Cmd + S` or clicking **Save**. The file has the format the audio was generated in; to choose a format, use the AppleScript [`save audio`](applescript.md#save-audio) command.

## Speak Text on Screen

<figure>
  <img src="images/ocr-selection.svg" alt="OCR Selection" style="max-width: 720px;">
  <figcaption>Drag over the text to read</figcaption>
</figure>

Text in a region of the screen is recognized and put in the speech panel:

1. Press `Ctrl + Option + Shift + O`, or choose **Speak Text on Screen...** in the menu
2. Drag to select the region containing text
3. Recognized text appears in the speech panel
4. Edit if needed, then press Speak

The text is recognized on the Mac, with the Vision framework of macOS.

## Translation

<figure>
  <img src="images/translation-controls.svg" alt="Translation Controls" style="max-width: 720px;">
  <figcaption>A translated text, with Show Original to go back</figcaption>
</figure>

The text in either panel can be translated on the Mac (macOS 26 or later). No API key is needed, and about 18 languages are available.

### How to Use

1. Enter or transcribe text in either panel
2. Choose the target language from the arrow beside the translate button
3. Click the button, which names the language, such as **Translate to 日本語**
4. Click **Show Original** to go back

The text needs 3 or more characters. Choosing a language does not translate by itself.

**Speech language**: After a translation, the speech language changes to the target language. **Show Original** restores the previous one.

To translate with a cloud provider, see [Translation with External Providers](advanced.md#translation-with-external-providers).

## Text Replacement

Rules replace patterns in transcribed text and in text to read aloud.

### Built-in Patterns

| Pattern | Example | Default Replacement |
|---------|---------|---------------------|
| URLs | `https://example.com` | " URL " |
| Email | `user@example.com` | " Email " |
| File Paths | `/path/to/file` | " Path " |

Each pattern can be toggled on/off with customizable replacement text.

### Custom Rules

Add your own rules in **Settings** > **Text Replacement**. A rule replaces the text exactly as you type it; it is not a regular expression. Rules can be exported and imported as JSON files.

The transcription panel applies the rules when a recording stops, and when a file is transcribed or a past transcription is opened. The replaced text has an orange underline; point at it to see what it replaced. Text you type in the panel is left as it is. The floating mic applies the rules to the text it pastes.

The speech panel underlines the text that will be replaced when it is spoken.

## Keyboard Shortcuts

### Shortcuts for Any App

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

The shortcuts inside the panels can be changed in **Settings** > **Shortcuts**.

## Panels in Front of Other Apps

Choose when a panel stays in front of other apps in **Settings** > **General** > **Keep in Front of Other Apps**:

- **While in Use**: During a transcription or speech, including paused speech
- **Always**: Whenever a panel is open
- **Never**: The panel behaves like any other macOS window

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
  <figcaption>General: Launch at login, when panels stay in front, text size, permissions</figcaption>
</figure>

<figure>
  <img src="images/settings-stt.svg" alt="Transcription Settings" style="max-width: 720px;">
  <figcaption>Transcription: Provider, model, language, audio input, panel behavior, history</figcaption>
</figure>

<figure>
  <img src="images/settings-tts.svg" alt="Speech Settings" style="max-width: 720px;">
  <figcaption>Speech: Provider, model, voice, audio output, speed, panel behavior</figcaption>
</figure>

<figure>
  <img src="images/settings-translation.svg" alt="Translation Settings" style="max-width: 720px;">
  <figcaption>Translation: Provider, model, target language, subtitle translation</figcaption>
</figure>

<figure>
  <img src="images/settings-subtitle.svg" alt="Subtitle Settings" style="max-width: 720px;">
  <figcaption>Subtitles: On/off, position, lines, text size, opacity</figcaption>
</figure>

<figure>
  <img src="images/settings-shortcuts.svg" alt="Shortcuts Settings" style="max-width: 720px;">
  <figcaption>Shortcuts: For any app and for the panels</figcaption>
</figure>

<figure>
  <img src="images/settings-text-replacement.svg" alt="Text Replacement Settings" style="max-width: 720px;">
  <figcaption>Text Replacement: Built-in patterns and custom rules</figcaption>
</figure>

For API keys, see [API Key Setup](advanced.md#api-key-setup).

## Privacy & Security

- **macOS**: Speech and translation run on the Mac. Speech recognition runs on the Mac on macOS 26 or later; on macOS 14 and 15, and when file transcription falls back to the system recognizer, macOS may send audio to Apple's servers.
- **API Keys**: Stored in macOS Keychain, never transmitted except to the respective provider.
- **No Telemetry**: SpeechDock does not collect or transmit usage data.

## Troubleshooting

### Transcription does not work

1. Check that the microphone is allowed. On macOS 14 and 15, the macOS provider also needs **System Settings** > **Privacy & Security** > **Speech Recognition**
2. For system or app audio, check the Screen Recording permission. If an app is missing from the list, open that app and choose **Refresh Apps** in the audio input menu
3. With a cloud provider, check its key in **Settings** > **API Keys** ([API Key Setup](advanced.md#api-key-setup)), and try the macOS provider to see whether the problem is with that provider
4. Try restarting the app

### Speech does not work

1. Check audio output is not muted
2. Try selecting a different output device
3. With a cloud provider, check its key in **Settings** > **API Keys**, and try the macOS provider to see whether the problem is with that provider
4. Try restarting the app

### Shortcuts not responding

1. If nothing opens, look in **Settings** > **Shortcuts** for a shortcut that could not be registered or is used twice
2. Choose another shortcut if another app uses the same one, or restore the defaults there
3. If the panel opens but the selected text is not read or the text is not pasted, allow System & App Protection Override (Accessibility before macOS 27.3)

### Text on the screen is not read

1. Check Screen Recording permission is granted
2. Try selecting a larger region with clearer text
3. If it still fails after you allow Screen Recording, quit and reopen SpeechDock

---

**Previous**: [Home](index.md) | **Next**: [Advanced Features](advanced.md)

---
layout: default
title: Advanced Features
nav_order: 3
---

<p align="right"><a href="advanced_ja.html">日本語</a></p>

# SpeechDock — Advanced Features

This page covers the features that use cloud providers and their API keys. They are optional: SpeechDock works with macOS speech recognition and synthesis without any key.

## API Key Setup

<figure>
  <img src="images/settings-apikeys.svg" alt="API Keys Settings" style="max-width: 720px;">
  <figcaption>API Keys: one row for each cloud provider</figcaption>
</figure>

To use cloud providers, open **Settings** > **API Keys** and click **Add Key...** beside the provider:

| Provider | Get API Key | Environment Variable |
|----------|-------------|---------------------|
| **OpenAI** | [OpenAI Platform](https://platform.openai.com/api-keys) | `OPENAI_API_KEY` |
| **Google Gemini** | [Google AI Studio](https://aistudio.google.com/apikey) | `GEMINI_API_KEY` |
| **ElevenLabs** | [ElevenLabs Settings](https://elevenlabs.io/app/settings/api-keys) | `ELEVENLABS_API_KEY` |
| **Grok (xAI)** | [xAI Console](https://console.x.ai/) | `XAI_API_KEY` (`GROK_API_KEY` also accepted) |

API keys are stored in the macOS Keychain. Environment variables can be used instead. Grok also accepts the older name `GROK_API_KEY`; `XAI_API_KEY` is used when both are set, and saving a Grok key in Settings stores it as `XAI_API_KEY` and removes the item saved under the older name.

### 1Password References
{: #op-references }

Instead of the key itself, a field (or an environment variable) can hold a 1Password secret reference such as `op://Private/OpenAI/credential`. SpeechDock reads it with the [1Password CLI](https://developer.1password.com/docs/cli/) (`op`), found on your `PATH`, in `/opt/homebrew/bin` or in `/usr/local/bin`.

Setup, on each Mac that runs SpeechDock (the CLI is not synced with your 1Password settings):

1. Install the CLI. It is separate from the 1Password app, which alone is not enough: `brew install --cask 1password-cli`
2. In the 1Password app, turn on **Settings** > **Developer** > **Integrate with 1Password CLI**. SpeechDock reads references through this integration; when it is off, reading usually fails as "not signed in".
3. To check a reference without showing the key, run in a terminal: `op read "op://Private/OpenAI/credential" >/dev/null && echo OK`

- Click **Add Key...** (or **Edit...**), and paste the reference. SpeechDock reads it from 1Password right away and shows whether it could be read. **Check** and **Save** send the key to the provider to verify it; nothing is sent before. A typed reference is read when you click **Check** or **Save**. Quotes around a reference, as 1Password's **Copy Secret Reference** gives it, are removed.
- Only the reference is stored in the Keychain. The value it reads to stays in SpeechDock's memory until it quits and is never written to disk or logs.
- All references are read together, with one approval, when **Settings** > **API Keys** opens or when a key is first needed. Starting SpeechDock (for example at login) does not ask for approval.
- If a reference cannot be read (op not installed, not signed in, approval declined, item not found), that provider is treated as having no key, and Settings shows the reason. Click **Try Again** to read it once more; a declined approval is not asked again until you do.
- If a provider rejects a key read from a reference (HTTP 401 or 403), the reference is read again the next time the key is used, once.
- SpeechDock runs `op` only if it is signed by 1Password; otherwise the reference fails with "1Password CLI (op) could not be verified".
- `op` is started as its own process for macOS privacy purposes, as when you run it in a terminal, so it can reach the 1Password app. On a macOS version where this is not possible, references may fail with "not signed in".

## Cloud Providers for Transcription

Each cloud provider has its own models for real-time transcription.

| Provider | Models | Notes |
|----------|--------|----------|
| **OpenAI** | GPT Realtime Whisper, GPT Live Transcribe, GPT Transcribe | File transcription uses GPT Transcribe |
| **Google Gemini** | Gemini 3.5 Transcribe Live, Gemini 3.8 Live | File transcription uses Gemini 3.8 Flash |
| **ElevenLabs** | Scribe v3 Live | File transcription uses Scribe v3 |
| **Grok** | Grok STT | File transcription uses the xAI Speech to Text API |

Select the provider in **Settings** > **Transcription**.

## Cloud Providers for Speech

Each cloud provider has its own voices.

| Provider | Models | Voices |
|----------|--------|--------|
| **OpenAI** | GPT Audio 1.5 | alloy, ash, ballad, cedar, coral, echo, fable, marin, nova, onyx, sage, shimmer, verse |
| **Google Gemini** | Gemini 3.8 Flash TTS (default), Gemini 3.8 Flash-Lite TTS | 30 multilingual voices (Zephyr, Kore, Puck, etc.) |
| **ElevenLabs** | Eleven v3, Eleven Flash v2.5 | The voices of your ElevenLabs account |
| **Grok** | Grok TTS | 26 voices including eve, ara, rex, sal and leo (25+ languages, auto-detected) |

OpenAI reads the text in parts, and playback starts when the first part is ready. Each part is checked against your text; a part that was not read as written is left out, and the panel says so when playback ends. Saving audio requires every part to be read as written. The check uses the text the model reports, so a small mispronunciation can go unnoticed.

For the speed of playback and of saved audio, see [Speed of Playback and Saved Audio](#speed-of-playback-and-saved-audio).

### Voice Tags (Expressive Markup)

Some providers support inline voice tags that control delivery (laughter, whispers, pauses, etc.). Tags are typed directly in the speech panel alongside the text.

| Provider | Inline tags | Wrapping tags | Example |
|----------|-------------|---------------|---------|
| **Gemini 3.8 TTS** | `[whispers]`, `[excited]`, `[sighs]`, `[laughs]`, `[sarcastic]`, `[crying]`, `[tired]`, etc. | — | `Welcome! [excited] Let's go.` |
| **Grok TTS** | `[pause]`, `[long-pause]`, `[laugh]`, `[sigh]`, `[gulp]`, `[inhale]`, `[exhale]` | `<soft>`, `<loud>`, `<slow>`, `<fast>`, `<whisper>`, `<sing>` | `I have <whisper>a secret</whisper>.` |
| **ElevenLabs v3** | `[laughs]`, `[sighs]`, `[whispers]`, `[excited]`, `[tired]`, etc. | — | `That was hilarious! [laughs]` |

**Voice Tags for Expression** in the speech panel's "…" menu opens the provider's official tag documentation.

### Voice and Model Selection

Each provider offers different voices and models. Select them in:
- **Settings** > **Speech** (persistent setting)
- The top of the speech panel

### Audio Output Device

Speech can be played on any audio output device (speakers, headphones, virtual devices). Choose it in **Settings** > **Speech** or in the speech panel's "…" menu.

## Audio File Transcription

<figure>
  <img src="images/file-transcription.svg" alt="File Transcription" style="max-width: 720px;">
  <figcaption>Drop an audio file on the transcription panel</figcaption>
</figure>

Audio files can be transcribed with a cloud provider, or with macOS on macOS 26 or later.

| Provider | Formats accepted | Max Size | Max Duration | API |
|----------|---------|----------|--------------|-----|
| **macOS** (26+) | MP3, WAV, M4A, AAC, AIFF, WebM, OGG, FLAC, MP4 | 100 MB | No limit | SpeechAnalyzer; system recognition fallback |
| **OpenAI** | MP3, WAV, M4A, WebM, OGG, FLAC, MP4 | 25 MB | No limit | GPT Transcribe |
| **Gemini** | MP3, WAV, M4A, AAC, AIFF, WebM, OGG, FLAC, MP4 | 14 MB | ~10 min | generateContent |
| **ElevenLabs** | MP3, WAV, M4A, AAC, AIFF, WebM, OGG, FLAC, MP4 | 25 MB | ~2 hours | Scribe v3 |
| **Grok** | MP3, WAV, M4A, AAC, WebM, OGG, FLAC, MP4 | 100 MB | No limit | xAI Speech to Text |

These are the formats the chooser and the drop areas accept; whether a file can be decoded also depends on the provider. macOS file transcription requires macOS 26 or later and no API key. SpeechAnalyzer processes supported languages on-device; fallback recognition may use Apple’s servers and require an internet connection.

### How to Transcribe

**Drag & Drop**: Drag an audio file onto the transcription panel's text area.

**Menu Bar**: Select **Transcribe Audio File...** from the SpeechDock menu bar.

Point at **Transcribe Audio File...** to see the formats and limits of the current provider.

## Translation with External Providers

macOS translates on the Mac, into about 18 languages, and needs macOS 26. Cloud providers translate into any of the 25 languages listed under [Language Selection](#language-selection), and work on macOS 14 or later.

### Translation Providers and Models

| Provider | Models | Notes |
|----------|--------|-------|
| **macOS** (default) | System | On-device, no API key, macOS 26+ |
| **OpenAI** | GPT-5.4 Mini (default), GPT-6 Luna | API key |
| **Gemini** | Gemini 3.5 Flash Lite (default), Gemini 3.1 Pro | API key |
| **Grok** | Grok 4.20 Fast (default), Grok 4.7 | API key |

### Switching Translation Provider

- **Settings** > **Translation**
- **Panel**: The arrow beside the translate button, under **Provider** and **Model**

### Translation Provider Selection

The translation provider is set separately from the transcription and speech providers; changing one of those does not change it. Choose it in Settings or beside the translate button.

When the saved translation provider cannot be used, the panel and subtitles use another available provider. The translate button names it, and its menu gives the reason, such as “API key not set.” Your saved preference is retained.

## Subtitle Translation

Subtitles can be translated as you speak. This works with all audio sources (microphone, system audio, app audio).

### How It Works

1. Turn on subtitles (`Ctrl + Option + S`)
2. Click the translate icon at the top of the subtitles to turn translation on. If the icon cannot be clicked, first choose a target language different from the transcription language beside it, then click the icon
3. Once translation is on, you can change the provider and the target language beside the icon
4. Start recording. The translation replaces the original text as you speak; to see both, turn on **Settings** > **Translation** > **Show the original above the translation**

### Translation Providers for Subtitles

| Provider | Wait after the last change to the text |
|----------|----------|
| **macOS** | 200 ms |
| **OpenAI** | 400 ms |
| **Gemini** | 350 ms |
| **Grok** | 350 ms |

Subtitle translation uses each provider's default model, whatever model is chosen for the panels.

### Features

- **Cache**: A phrase translated before is taken from a cache (up to 200 entries)
- **Context**: Cloud providers receive the recent sentences as context
- **Finished sentences**: The wait in the table does not apply to a sentence the recognizer has finished
- **Shared settings**: The subtitles and the panels share the provider and the target language

### Limitations

- Translation adds some latency compared to transcription-only mode
- Cloud providers require API keys and internet connection
- macOS provider requires macOS 26+ and downloaded language packs

## Language Selection

Cloud transcription detects the language or uses the one you choose. macOS transcription needs a chosen language and starts with the language of your Mac. Cloud speech generally detects the language from the text; with ElevenLabs and Grok you can also choose it.

The languages to choose from, also as translation targets: English, Japanese, Chinese, Korean, Spanish, French, German, Italian, Portuguese, Russian, Arabic, Hindi, Dutch, Polish, Turkish, Indonesian, Vietnamese, Thai, Bengali, Gujarati, Kannada, Malayalam, Marathi, Tamil and Telugu. Which of them work depends on the provider.

## Speed of Playback and Saved Audio

The speed is set from 0.5x to 2.0x in Settings and in the speech panel, and from 0.25 to 4.0 with the AppleScript `tts speed` property. It can be changed during playback.

| Provider | Playback | Saved audio |
|----------|----------|-------------|
| macOS | Chosen speed | Chosen speed |
| OpenAI, Gemini, ElevenLabs, Grok | Chosen speed | Original speed |

With Grok, text can also be wrapped in `<slow>...</slow>` or `<fast>...</fast>`.


## Privacy Considerations

When using cloud providers:
- Audio to transcribe and text to read aloud or translate are sent to the respective provider's API for processing
- Each provider has its own privacy policy and data retention rules
- macOS speech and translation run on the Mac. macOS speech recognition runs on the Mac on macOS 26 or later; on macOS 14 and 15, and when file transcription falls back to the system recognizer, macOS may send audio to Apple's servers
- API keys are stored in macOS Keychain and never shared between providers


### Panels, files, and accessibility

The floating mic supports accessibility activation and shows a one-time hint; Reduce Motion disables its pulse. Panels have opaque backgrounds.

File transcription appends to the text already in the panel. An empty recognition result leaves it unchanged. The chooser and drop areas accept MP3, WAV, M4A, AAC, AIFF/AIF, WebM, OGG, FLAC, and MP4, except AAC and AIFF/AIF with OpenAI, and AIFF/AIF with Grok; decoding still depends on the chosen provider. Local macOS transcription allows up to 100 MB with no duration limit. Cloud providers retain their displayed size limits. While speech recognition downloads a language model for the first time, it shows progress separately and can be cancelled.

Stopping subtitles keeps the overlay and its text visible. Use Close to remove it. Alerts and save dialogs attach to the active window. Window positions are fitted to connected displays after a display change. If an automatic paste cannot be confirmed, SpeechDock leaves the text on the clipboard and says so. Shortcut registration failures and duplicate panel shortcuts appear in Settings.

### Spaces and full screen

Subtitles, the floating mic and its text, the command palette, and the menu open on the current Space and can accompany another app in full screen. They do not appear on every Space. Open or invoke a tool again to bring it to the active Space. Editable STT/speech panels activate SpeechDock and show its Dock icon; opening them from another app’s full screen moves to a normal desktop Space. Settings follows normal macOS window behavior. OCR captures the selected display region using ScreenCaptureKit.

---

**Previous**: [Basic Features](basics.md) | **Next**: [AppleScript Automation](applescript.md)

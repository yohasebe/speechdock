---
layout: default
title: Advanced Features
nav_order: 3
---

<p align="right"><a href="advanced_ja.html">日本語</a></p>

# SpeechDock — Advanced Features

This page covers features that require API keys from cloud providers. These are optional enhancements — SpeechDock works fully with macOS native STT/TTS without any API keys.

## API Key Setup

<figure>
  <img src="images/settings-apikeys.svg" alt="API Keys Settings" style="max-width: 720px;">
  <figcaption>API Keys — One row for each cloud provider</figcaption>
</figure>

To use cloud providers, open **Settings** > **API Keys** and click **Add Key...** beside the provider:

| Provider | Get API Key | Environment Variable |
|----------|-------------|---------------------|
| **OpenAI** | [OpenAI Platform](https://platform.openai.com/api-keys) | `OPENAI_API_KEY` |
| **Google Gemini** | [Google AI Studio](https://aistudio.google.com/apikey) | `GEMINI_API_KEY` |
| **ElevenLabs** | [ElevenLabs Settings](https://elevenlabs.io/app/settings/api-keys) | `ELEVENLABS_API_KEY` |
| **Grok (xAI)** | [xAI Console](https://console.x.ai/) | `XAI_API_KEY` (`GROK_API_KEY` also accepted) |

API keys are securely stored in macOS Keychain. Alternatively, you can set environment variables for development. Grok also accepts the older name `GROK_API_KEY`; `XAI_API_KEY` is used when both are set, and saving a Grok key in Settings stores it as `XAI_API_KEY` and removes the item saved under the older name.

### 1Password References
{: #1password-references }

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

## Cloud STT Providers

Cloud providers offer higher accuracy, more language support, and specialized features compared to macOS native STT.

| Provider | Models | Features |
|----------|--------|----------|
| **OpenAI** | GPT Realtime Whisper, GPT Live Transcribe, GPT Transcribe | Streaming deltas (Whisper), high accuracy, 100+ languages |
| **Google Gemini** | Gemini 3.5 Transcribe Live, Gemini 3.8 Live | Streaming speech-to-text; file transcription uses Gemini 3.8 Flash |
| **ElevenLabs** | Scribe v3 Live | Low latency, natural punctuation |
| **Grok** | Grok STT | xAI's dedicated streaming speech-to-text |

Select the provider in **Settings** > **Transcription**.

## Cloud TTS Providers

Cloud TTS provides natural-sounding voices with various styles and languages.

| Provider | Models | Voices |
|----------|--------|--------|
| **OpenAI** | GPT Audio 1.5 | alloy, ash, ballad, cedar, coral, echo, fable, marin, nova, onyx, sage, shimmer, verse |
| **Google Gemini** | Gemini 3.8 Flash TTS (default), Gemini 3.8 Flash-Lite TTS | 30 multilingual voices (Zephyr, Kore, Puck, etc.) |
| **ElevenLabs** | Eleven v3, Eleven Flash v2.5 | Large voice library |
| **Grok** | Grok TTS | 26 voices including eve, ara, rex, sal and leo (25+ languages, auto-detected) |

OpenAI reads the text in parts, and playback starts when the first part is ready. Each part is checked against your text; a part that was not read as written is left out, and the panel says so when playback ends. Saving audio requires every part to be read as written. The check uses the text the model reports, so a small mispronunciation can go unnoticed.

Gemini TTS playback speed can be adjusted from 0.5–2.0x. Saved audio retains its original pace.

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

Route TTS playback to any audio output device (speakers, headphones, virtual devices). Select in **Settings** > **Speech** or in the speech panel's "…" menu.

## Audio File Transcription

<figure>
  <img src="images/file-transcription.svg" alt="File Transcription" style="max-width: 720px;">
  <figcaption>File Transcription — Drag and drop audio files to transcribe</figcaption>
</figure>

Transcribe pre-recorded audio files. Available with cloud STT providers and macOS native (macOS 26+).

| Provider | Formats | Max Size | Max Duration | API |
|----------|---------|----------|--------------|-----|
| **macOS** (26+) | MP3, WAV, M4A, AAC, AIFF, FLAC, MP4 | 100 MB | No limit | SpeechAnalyzer; system recognition fallback |
| **OpenAI** | MP3, WAV, M4A, FLAC, WebM, OGG, MP4 | 25 MB | Unlimited | GPT Transcribe |
| **Gemini** | MP3, WAV, AAC, OGG, FLAC | 14 MB | ~10 min | generateContent |
| **ElevenLabs** | MP3, WAV, M4A, OGG, FLAC | 25 MB | ~2 hours | Scribe v3 |
| **Grok** | MP3, WAV, M4A, AAC, OGG, FLAC, WebM, MP4 | 100 MB | No limit | xAI Speech to Text |

**Note**: macOS file transcription requires macOS 26 or later and no API key. SpeechAnalyzer processes supported languages on-device; fallback recognition may use Apple’s servers and require an internet connection.

### How to Transcribe

**Drag & Drop**: Drag an audio file onto the transcription panel's text area.

**Menu Bar**: Select **Transcribe Audio File...** from the SpeechDock menu bar.

Point at **Transcribe Audio File...** to see the formats and limits of the current provider.

## Translation with External Providers

While macOS on-device translation supports ~18 languages, cloud providers offer:
- 25+ languages (all languages in the language list)
- Higher translation quality using LLMs
- Works on macOS 14+ (no macOS 26 requirement)

### Translation Providers and Models

| Provider | Models | Notes |
|----------|--------|-------|
| **macOS** (default) | System | On-device, no API key, macOS 26+ |
| **OpenAI** | GPT-5.4 Mini (default), GPT-6 Luna | Fast, high quality |
| **Gemini** | Gemini 3.5 Flash Lite (default), Gemini 3.1 Pro (Preview) | Fast, multilingual |
| **Grok** | Grok 4.20 Fast (default), Grok 4.7 | Fast translation |

### Switching Translation Provider

- **Settings** > **Translation**
- **Panel**: The arrow beside the translate button, under **Provider** and **Model**

### Translation Provider Selection

The translation provider is independent of STT and TTS. Changing a speech provider does not change the translation provider. Choose it in Settings or beside the translate button.

When the saved translation provider cannot be used, the panel and subtitles use another available provider. The translate button names it, and its menu gives the reason, such as “API key not set.” Your saved preference is retained.

## Subtitle Real-time Translation

Subtitles can be translated as you speak. This works with all audio sources (microphone, system audio, app audio).

### How It Works

1. Turn on subtitles (`Ctrl + Option + S`)
2. Click the translate icon at the top of the subtitles
3. Choose the provider and the target language beside it
4. Start recording — translations appear in real-time

### Translation Providers for Subtitles

| Provider | Debounce | Best For |
|----------|----------|----------|
| **macOS** | 200ms | Fast, local, privacy-focused |
| **OpenAI** | 400ms | High quality, many languages |
| **Gemini** | 350ms | Good balance of speed and quality |
| **Grok** | 350ms | Fast translation |

**Note**: Subtitle translation uses the provider's default model for optimal performance. This is independent of the model selected in the panel translation settings.

### Features

- **Caching** — Repeated phrases are translated instantly from cache (up to 200 entries)
- **Context-aware** — LLM providers use recent sentences as context for better translations
- **Pause detection** — Automatically triggers translation after 1.5 seconds of silence
- **Shared settings** — The subtitles and the panels share the provider and the target language

### Limitations

- Translation adds some latency compared to transcription-only mode
- Cloud providers require API keys and internet connection
- macOS provider requires macOS 26+ and downloaded language packs

## Language Selection

Cloud STT detects the language or uses the one you choose. macOS STT needs a chosen language and starts with the language of your Mac. Cloud TTS generally detects the language from the text; the manual TTS language picker is available for ElevenLabs and Grok.

## TTS Speed Control (Save Audio)

When saving audio to a file, speed is controlled differently from real-time playback:

| Provider | Parameter | Range | Notes |
|----------|-----------|-------|-------|
| OpenAI | — | 0.5–2.0 (playback) | GPT Audio 1.5 uses local playback rate only; saved audio retains its original pace |
| ElevenLabs | — | 0.5–2.0 (playback) | Local playback rate only; saved audio retains its original pace |
| Gemini | — | 0.5–2.0 (playback) | Gemini 3.8 TTS uses local playback rate only; saved audio retains its original pace. No pace instructions are added to the text |
| macOS | Words per minute | 50–500 | Based on 175 wpm baseline |
| Grok | — | — | No speed parameter; wrap text with `<slow>...</slow>` or `<fast>...</fast>` for pacing |

The playback ranges are those of the slider in Settings; the AppleScript `tts speed` property accepts 0.25 to 4.0 for every provider.

For real-time playback, speed is controlled locally via audio processing for providers that support it, allowing dynamic adjustment during playback.

## Privacy Considerations

When using cloud providers:
- Audio to transcribe and text to read aloud or translate are sent to the respective provider's API for processing
- Each provider has its own privacy policy and data retention rules
- For maximum privacy, use macOS native providers (all processing on-device)
- API keys are stored in macOS Keychain and never shared between providers


### Panels, files, and accessibility

The floating mic supports accessibility activation and shows a one-time hint; Reduce Motion disables its pulse. Panels have opaque backgrounds.

File transcription appends to the text already in the panel. An empty recognition result leaves it unchanged. The chooser and drop areas accept MP3, WAV, M4A, AAC, AIFF/AIF, WebM, OGG, FLAC, and MP4, except AAC and AIFF/AIF with OpenAI; decoding still depends on the chosen provider. Local macOS transcription allows up to 100 MB with no duration limit. Cloud providers retain their displayed size limits. Speech recognition downloads its initial language model before opening the microphone, shows progress separately, and can be cancelled.

Stopping subtitles keeps the overlay and its text visible. Use Close to remove it. Alerts and save dialogs attach to the active window. Window positions are fitted to connected displays after a display change. If an automatic paste cannot be confirmed, SpeechDock leaves the text on the clipboard and says so. Shortcut registration failures and duplicate panel shortcuts appear in Settings.

### Spaces and full screen

Subtitles, the floating mic, its HUD, the command palette, and the menu open on the current Space and can accompany another app in full screen. They do not appear on every Space. Open or invoke a tool again to bring it to the active Space. Editable STT/speech panels activate SpeechDock and show its Dock icon; opening them from another app’s full screen moves to a normal desktop Space. Settings follows normal macOS window behavior. OCR captures the selected display region using ScreenCaptureKit.

---

**Previous**: [Basic Features](basics.md) | **Next**: [AppleScript Automation](applescript.md)

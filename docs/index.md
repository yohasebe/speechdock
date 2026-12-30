---
layout: default
title: Home
nav_order: 1
---

<p align="right"><a href="index_ja.html">日本語</a></p>

<p align="center">
  <img src="images/icon.png" alt="SpeechDock" width="128" height="128">
</p>

# SpeechDock
{: .text-center }

**Speak and listen, from anywhere on your Mac.**
{: .text-center .fs-6 }

[Download](https://github.com/yohasebe/SpeechDock/releases){: .btn .btn-primary .mr-2 }
[View on GitHub](https://github.com/yohasebe/SpeechDock){: .btn }
{: .text-center }

---

## What is SpeechDock?

**Speech** — SpeechDock reads text aloud: text you select in another app, type or paste into its panel, or pick from a region of the screen.

**Transcription** — SpeechDock turns speech into text as it is spoken. The audio can come from a microphone, from everything your Mac plays, or from one app.

SpeechDock runs from the menu bar and from shortcuts that work in any app. It works without API keys; the first time a language is used, macOS may download its model.

---

## Architecture

<p align="center">
  <img src="images/architecture.png" alt="SpeechDock Architecture" style="max-width: 720px;">
</p>

---

## Key Features

### Speech-to-Text (STT)
- **Audio sources** — Microphone, system audio, or the audio of one app
- **Real-time transcription** — See text as you speak
- **Subtitles** — Floating overlay for presentations and meetings
- **Floating mic** — Dictate into any app without opening a panel

### Text-to-Speech (TTS)
- **Text sources** — Typed or pasted text, a selection in another app, or text on the screen
- **Voices** — The voices of macOS or of a cloud provider
- **Speed control** — Adjust playback speed in real-time (0.5x to 2.0x)
- **Save audio** — Export speech to audio files

### Translation
- **On-device translation** — No API keys required (macOS 26+)
- **Languages** — About 18 on the Mac, up to 25 with a cloud provider
- **With speech** — A translated text can be read aloud in the speech panel

### Cloud Providers (Optional)
- **OpenAI** — GPT Realtime Whisper / GPT Live Transcribe / GPT Transcribe (STT), GPT Audio 1.5 (TTS)
- **Google Gemini** — Gemini 3.5 Transcribe Live / 3.8 Live and Gemini 3.8 Flash for files (STT), Gemini 3.8 Flash / Flash-Lite TTS (TTS)
- **ElevenLabs** — Scribe v3 (STT), Eleven v3 (TTS)
- **Grok (xAI)** — Grok STT (STT), Grok TTS (TTS)

---

## Requirements

- macOS 14.0 (Sonoma) or later
- Apple Silicon Mac (M1/M2/M3/M4)

---

## Documentation

| Page | Description |
|:-----|:------------|
| [Basic Features](basics.html) | Installation, STT, TTS, OCR, Subtitles, Shortcuts |
| [Advanced Features](advanced.html) | Cloud providers, API keys, File transcription |
| [AppleScript](applescript.html) | Automation and scripting |

---

## Screenshots

<figure>
  <img src="images/stt-panel.svg" alt="Transcription Panel" style="max-width: 720px;">
  <figcaption>Transcription panel</figcaption>
</figure>

<figure>
  <img src="images/tts-panel.svg" alt="Speech Panel" style="max-width: 720px;">
  <figcaption>Speech panel</figcaption>
</figure>

<figure>
  <img src="images/quick-transcription.svg" alt="Quick Transcription" style="max-width: 720px;">
  <figcaption>Quick Transcription — Clicking the button stops recording and pastes the transcribed text at the cursor</figcaption>
</figure>

<figure>
  <img src="images/subtitle-overlay.svg" alt="Subtitles" style="max-width: 100%;">
  <figcaption>Subtitles — Real-time transcription as floating subtitles</figcaption>
</figure>

---

## License

SpeechDock is released under the [Apache License 2.0](https://github.com/yohasebe/SpeechDock/blob/main/LICENSE).

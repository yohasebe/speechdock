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

**Speech**: SpeechDock reads text aloud: text you select in another app, type or paste into its panel, or pick from a region of the screen.

**Transcription**: SpeechDock turns speech into text as it is spoken. The audio can come from a microphone, from everything your Mac plays, or from one app.

SpeechDock runs from the menu bar and from shortcuts that work in any app. It works without API keys; the first time a language is used, macOS may download its model.

---

## Start Here

1. [Install SpeechDock](basics.md#installation) with Homebrew or from the `.dmg`.
2. Make a [first recording and a first reading](basics.md#first-steps). No API key is needed.
3. Press `Ctrl + Option + /` in any app to see the main commands.

---

## Find by Purpose

| To | Use | Guide |
|:---|:----|:------|
| Transcribe a microphone, everything your Mac plays, or one app | `Ctrl + Option + R` | [Transcription](basics.md#transcription) |
| Dictate into another app with the floating mic | `Ctrl + Option + M` | [Floating Mic](basics.md#floating-mic) |
| Show the transcription as subtitles, with translation | `Ctrl + Option + S` shows the subtitles; record and translate with the buttons on them | [Subtitles](basics.md#subtitles) |
| Transcribe an audio file | **Transcribe Audio File...** in the menu | [Audio File Transcription](advanced.md#audio-file-transcription) |
| Read aloud text you select, type or paste | `Ctrl + Option + T` | [Speech](basics.md#speech) |
| Read aloud text on the screen | `Ctrl + Option + Shift + O`, drag over the text, then **Speak** | [Speak Text on Screen](basics.md#speak-text-on-screen) |
| Translate the text in a panel | The translate button in the panel | [Translation](basics.md#translation) |
| Use a cloud provider | **Settings** > **API Keys** | [API Key Setup](advanced.md#api-key-setup) |
| Run SpeechDock from scripts | AppleScript | [AppleScript](applescript.md) |

---

## Guides

| Page | Contents |
|:-----|:---------|
| [Basic Features](basics.md) | Transcription, speech, subtitles, the floating mic, translation, shortcuts, settings, troubleshooting |
| [Advanced Features](advanced.md) | Cloud providers, API keys, 1Password references, file transcription, subtitle translation |
| [AppleScript](applescript.md) | Commands, properties, examples, error codes |

---

## Architecture

<p align="center">
  <img src="images/architecture.png" alt="SpeechDock Architecture" style="max-width: 720px;">
</p>

---

## Screenshots

<figure>
  <img src="images/stt-panel.svg" alt="Transcription Panel" style="max-width: 720px;">
  <figcaption>The transcription panel</figcaption>
</figure>

<figure>
  <img src="images/tts-panel.svg" alt="Speech Panel" style="max-width: 720px;">
  <figcaption>The speech panel</figcaption>
</figure>

<figure>
  <img src="images/quick-transcription.svg" alt="Floating Mic" style="max-width: 720px;">
  <figcaption>The floating mic. Clicking it again stops the recording</figcaption>
</figure>

<figure>
  <img src="images/subtitle-overlay.svg" alt="Subtitles" style="max-width: 100%;">
  <figcaption>Subtitles</figcaption>
</figure>

---

## License

SpeechDock is released under the [Apache License 2.0](https://github.com/yohasebe/SpeechDock/blob/main/LICENSE).

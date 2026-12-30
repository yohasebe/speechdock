---
layout: default
title: ホーム
nav_exclude: true
search_exclude: true
lang: ja
---

<p align="right"><a href="index.html">English</a></p>

<p align="center">
  <img src="images/icon.png" alt="SpeechDock" width="128" height="128">
</p>

# SpeechDock
{: .text-center }

**Speak and listen, from anywhere on your Mac.**
{: .text-center .fs-6 }

[ダウンロード](https://github.com/yohasebe/SpeechDock/releases){: .btn .btn-primary .mr-2 }
[GitHub](https://github.com/yohasebe/SpeechDock){: .btn }
{: .text-center }

---

## SpeechDockとは？

**読み上げ** — テキストを読み上げます。ほかのアプリで選択した文章、パネルに入力またはペーストした文章、画面の一部から読み取った文字が対象です。

**文字起こし** — 話された言葉を、その場でテキストにします。音声は、マイク、Macが再生するすべての音、または1つのアプリの音から選べます。

メニューバーと、どのアプリでも使えるショートカットから操作します。APIキーなしで使えます。ある言語を初めて使うときは、macOSがその言語のモデルをダウンロードすることがあります。

---

## アーキテクチャ

<p align="center">
  <img src="images/architecture.png" alt="SpeechDock アーキテクチャ" style="max-width: 720px;">
</p>

---

## 主な機能

### 文字起こし (STT)
- **音声ソース** — マイク、システム音声、1つのアプリの音声
- **リアルタイム文字起こし** — 話しながらテキストを確認
- **字幕** — プレゼンや会議用のフローティングオーバーレイ
- **フローティングマイク** — パネルを開かずに、どのアプリにも音声入力

### 音声合成 (TTS)
- **テキストソース** — 入力またはペーストした文章、ほかのアプリでの選択、画面上の文字
- **音声** — macOSの声、またはクラウドプロバイダの声
- **速度調整** — リアルタイムで再生速度を調整（0.5x〜2.0x）
- **音声保存** — 音声をファイルにエクスポート

### 翻訳
- **オンデバイス翻訳** — APIキー不要（macOS 26以降）
- **言語** — Mac上では約18言語、クラウドプロバイダでは最大25言語
- **読み上げとの連携** — 翻訳した文章を読み上げパネルで読み上げられます

### クラウドプロバイダ（オプション）
- **OpenAI** — GPT Realtime Whisper / GPT Live Transcribe / GPT Transcribe（STT）、GPT Audio 1.5（TTS）
- **Google Gemini** — Gemini 3.5 Transcribe Live / 3.8 Live、ファイルは Gemini 3.8 Flash（STT）、Gemini 3.8 Flash / Flash-Lite TTS（TTS）
- **ElevenLabs** — Scribe v3（STT）、Eleven v3（TTS）
- **Grok (xAI)** — Grok STT（STT）、Grok TTS（TTS）

---

## 動作環境

- macOS 14.0 (Sonoma) 以降
- Apple Silicon Mac (M1/M2/M3/M4)

---

## ドキュメント

| ページ | 説明 |
|:-------|:-----|
| [基本機能](basics_ja.html) | インストール、STT、TTS、OCR、字幕、ショートカット |
| [高度な機能](advanced_ja.html) | クラウドプロバイダ、APIキー、ファイル文字起こし |
| [AppleScript](applescript_ja.html) | 自動化とスクリプティング |

---

## スクリーンショット

<figure>
  <img src="images/ja/stt-panel.svg" alt="Transcription Panel" style="max-width: 720px;">
  <figcaption>文字起こしのパネル</figcaption>
</figure>

<figure>
  <img src="images/ja/tts-panel.svg" alt="Speech Panel" style="max-width: 720px;">
  <figcaption>読み上げのパネル</figcaption>
</figure>

<figure>
  <img src="images/ja/quick-transcription.svg" alt="Quick Transcription" style="max-width: 720px;">
  <figcaption>クイック入力 — ボタンをクリックすると録音が停止し、文字起こしテキストがカーソル位置にペーストされます</figcaption>
</figure>

<figure>
  <img src="images/ja/subtitle-overlay.svg" alt="Subtitles" style="max-width: 100%;">
  <figcaption>字幕 — リアルタイム文字起こしをフローティング字幕として表示</figcaption>
</figure>

---

## ライセンス

SpeechDockは[Apache License 2.0](https://github.com/yohasebe/SpeechDock/blob/main/LICENSE)の下で公開されています。

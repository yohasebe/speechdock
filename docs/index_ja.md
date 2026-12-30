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

**読み上げ**: テキストを読み上げます。ほかのアプリで選択した文章、パネルに入力またはペーストした文章、画面の一部から読み取った文字が対象です。

**文字起こし**: 話された言葉を、その場でテキストにします。音声は、マイク、Macが再生するすべての音、または1つのアプリの音から選べます。

メニューバーと、どのアプリでも使えるショートカットから操作します。APIキーなしで使えます。ある言語を初めて使うときは、macOSがその言語のモデルをダウンロードすることがあります。

---

## 最初に

1. Homebrewまたは `.dmg` で、[SpeechDockをインストール](basics_ja.md#installation)します。
2. [最初の録音と読み上げ](basics_ja.md#first-steps)を試します。APIキーは要りません。
3. どのアプリでも `Ctrl + Option + /` を押すと、主なコマンドが並びます。

---

## 目的から探す

| したいこと | 操作 | ガイド |
|:---|:----|:------|
| マイク、Macが再生するすべての音、または1つのアプリの音を文字起こしする | `Ctrl + Option + R` | [文字起こし](basics_ja.md#transcription) |
| フローティングマイクで、ほかのアプリに音声で入力する | `Ctrl + Option + M` | [フローティングマイク](basics_ja.md#floating-mic) |
| 文字起こしを字幕として表示し、翻訳する | `Ctrl + Option + S` で字幕を表示し、字幕の上のボタンで録音と翻訳をする | [字幕](basics_ja.md#subtitles) |
| 音声ファイルを文字起こしする | メニューの **音声ファイルを文字起こし...** | [音声ファイルの文字起こし](advanced_ja.md#audio-file-transcription) |
| 選択、入力、ペーストしたテキストを読み上げる | `Ctrl + Option + T` | [読み上げ](basics_ja.md#speech) |
| 画面の文字を読み上げる | `Ctrl + Option + Shift + O` を押し、文字の上をドラッグして、**読み上げ** を押す | [画面の文字を読み上げ](basics_ja.md#speak-text-on-screen) |
| パネルのテキストを翻訳する | パネルの翻訳のボタン | [翻訳](basics_ja.md#translation) |
| クラウドプロバイダを使う | **設定** > **APIキー** | [APIキーの設定](advanced_ja.md#api-key-setup) |
| スクリプトからSpeechDockを動かす | AppleScript | [AppleScript](applescript_ja.md) |

---

## ガイド

| ページ | 内容 |
|:-----|:---------|
| [基本機能](basics_ja.md) | 文字起こし、読み上げ、字幕、フローティングマイク、翻訳、ショートカット、設定、トラブルシューティング |
| [高度な機能](advanced_ja.md) | クラウドプロバイダ、APIキー、1Passwordの参照、ファイルの文字起こし、字幕の翻訳 |
| [AppleScript](applescript_ja.md) | コマンド、プロパティ、例、エラーコード |

---

## アーキテクチャ

<p align="center">
  <img src="images/architecture.png" alt="SpeechDock アーキテクチャ" style="max-width: 720px;">
</p>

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
  <img src="images/ja/quick-transcription.svg" alt="Floating Mic" style="max-width: 720px;">
  <figcaption>フローティングマイク。もう一度クリックすると録音が止まります</figcaption>
</figure>

<figure>
  <img src="images/ja/subtitle-overlay.svg" alt="Subtitles" style="max-width: 100%;">
  <figcaption>字幕</figcaption>
</figure>

---

## ライセンス

SpeechDockは[Apache License 2.0](https://github.com/yohasebe/SpeechDock/blob/main/LICENSE)の下で公開されています。

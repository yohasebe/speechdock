<p align="center">
  <img src="assets/social-preview.png" alt="SpeechDock - Macのどこからでも、聞いて、話す" width="640">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/status-beta-orange" alt="Beta">
  <img src="https://img.shields.io/badge/macOS-14%2B-blue" alt="macOS 14+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-blue" alt="License"></a>
  <a href="https://github.com/yohasebe/speechdock/releases"><img src="https://img.shields.io/github/v/release/yohasebe/speechdock" alt="Release"></a>
  <img src="https://img.shields.io/badge/homebrew-tap-brown" alt="Homebrew">
</p>

## SpeechDockとは？

**文字起こし**: 話された言葉を、その場でテキストにします。音声は、マイク、Macが再生するすべての音、または1つのアプリの音から選べます。

**読み上げ**: テキストを読み上げます。ほかのアプリで選択した文章、パネルに入力またはペーストした文章、画面の一部から読み取った文字が対象です。

**字幕と翻訳**: 文字起こしを画面に字幕として表示し、最大25言語に翻訳できます。翻訳は、Mac上またはクラウドプロバイダで行います。

**メニューバーから**: メニューバーと、どのアプリでも使えるショートカットから操作します。APIキーなしで使え、クラウドプロバイダは任意です。

<p align="center">
  <img src="docs/images/ja/stt-panel.svg" alt="文字起こしのパネル" width="720">
  <img src="docs/images/ja/tts-panel.svg" alt="読み上げのパネル" width="720">
</p>

[English](README.md) | 日本語

## インストール

macOS 14（Sonoma）以降と、Apple Silicon搭載のMacが必要です。

```bash
brew tap yohasebe/speechdock
brew install --cask speechdock
```

更新は `brew upgrade --cask speechdock` で行います。[Releases](https://github.com/yohasebe/SpeechDock/releases)ページから `.dmg` をダウンロードして開き、SpeechDockをアプリケーションフォルダにドラッグする方法もあります。

## はじめに

アプリケーションからSpeechDockを起動します。メニューバーにアイコンが出ます。APIキーは要りません。ある言語を初めて使うときは、macOSがその言語のモデルをダウンロードすることがあります。

**文字起こしをする**

1. `Ctrl + Option + R` を押して、文字起こしのパネルを開きます。
2. `Cmd + R` で録音します。SpeechDockの権限の設定が開いたら、そこでマイクを許可して **完了** をクリックし、文字起こしのパネルに戻って、もう一度 `Cmd + R` を押します。 詳しくは[はじめに](https://yohasebe.github.io/speechdock/basics_ja.html#first-steps)を参照してください。
3. パネルに **話してください** と出たら話します。
4. `Cmd + S` で止めます。テキストはパネルに残り、編集、コピー、翻訳、保存ができます。

**テキストを読み上げる**

1. `Ctrl + Option + T` を押して、読み上げのパネルを開きます。
2. テキストを入力またはペーストして、`Cmd + Return` を押します。

**コマンドを探す**

どのアプリでも `Ctrl + Option + /` を押すと、コマンドパレットが開きます。主なコマンドが、それぞれ1つのキーとともに並びます。

## できること

| したいこと | 操作 | ガイド |
|----|-----|-------|
| マイク、Macが再生するすべての音、または1つのアプリの音を文字起こしする | `Ctrl + Option + R` | [文字起こし](https://yohasebe.github.io/speechdock/basics_ja.html#transcription) |
| フローティングマイクで、ほかのアプリに音声で入力する | `Ctrl + Option + M` | [フローティングマイク](https://yohasebe.github.io/speechdock/basics_ja.html#floating-mic) |
| 文字起こしを字幕として表示し、翻訳する | `Ctrl + Option + S` で字幕を表示し、字幕の上のボタンで録音と翻訳をする | [字幕](https://yohasebe.github.io/speechdock/basics_ja.html#subtitles) |
| 音声ファイルを文字起こしする | メニューの **音声ファイルを文字起こし...** | [音声ファイルの文字起こし](https://yohasebe.github.io/speechdock/advanced_ja.html#audio-file-transcription) |
| 選択、入力、ペーストしたテキストを読み上げる | `Ctrl + Option + T` | [読み上げ](https://yohasebe.github.io/speechdock/basics_ja.html#speech) |
| 画面の文字を読み上げる | `Ctrl + Option + Shift + O` を押し、文字の上をドラッグして、**読み上げ** を押す | [画面の文字を読み上げ](https://yohasebe.github.io/speechdock/basics_ja.html#speak-text-on-screen) |
| パネルのテキストを翻訳する | パネルの翻訳のボタン | [翻訳](https://yohasebe.github.io/speechdock/basics_ja.html#translation) |
| スクリプトからSpeechDockを動かす | AppleScript | [AppleScript](https://yohasebe.github.io/speechdock/applescript_ja.html) |

ショートカットは **設定** > **ショートカット** で変更できます。パネルの中のショートカットは、[キーボードショートカット](https://yohasebe.github.io/speechdock/basics_ja.html#keyboard-shortcuts)にあります。

## プロバイダ

macOSの音声認識と音声合成には、APIキーは要りません。クラウドプロバイダは、**設定** > **APIキー** でキーを追加すると使えます。詳しくは、[APIキーの設定](https://yohasebe.github.io/speechdock/advanced_ja.html#api-key-setup)を参照してください。

| プロバイダ | リアルタイムの文字起こし | 読み上げ | 翻訳 |
|----------|---------------|--------|-------------|
| **macOS** | システムの音声認識（macOS 26以降はSpeechAnalyzer） | システムの声 | Mac上（macOS 26以降） |
| **OpenAI** | GPT Realtime Whisper、GPT Live Transcribe、GPT Transcribe | GPT Audio 1.5 | GPT-5.4 Mini、GPT-6 Luna |
| **Google Gemini** | Gemini 3.5 Transcribe Live、Gemini 3.8 Live | Gemini 3.8 Flash TTS、Gemini 3.8 Flash-Lite TTS | Gemini 3.5 Flash Lite、Gemini 3.1 Pro |
| **ElevenLabs** | Scribe v3 Live | Eleven v3、Eleven Flash v2.5 | — |
| **Grok** | Grok STT | Grok TTS | Grok 4.20 Fast、Grok 4.7 |

## 権限

どの権限も任意で、それを使う機能にだけ必要です。

| 権限 | 用途 |
|------------|----------|
| **マイク** | マイクからの録音 |
| **システムとアプリの保護の上書き**（macOS 27.3 より前は **アクセシビリティ**） | ほかのアプリで選択したテキストの読み取りと、ほかのアプリへのペースト |
| **画面収録** | システム音声・アプリ音声の文字起こし、画面の文字の読み取り、ウインドウのサムネイル |

これらは初回の起動時に一度表示され、あとから **設定** > **一般** で確認できます。詳しくは、[権限](https://yohasebe.github.io/speechdock/basics_ja.html#permissions)を参照してください。

## 音声とテキストの送り先

- **macOS**: 読み上げと翻訳はMac上で処理します。音声認識は、macOS 26以降ではMac上で処理します。macOS 14・15の場合と、ファイルの文字起こしがシステムの認識に切り替わった場合は、macOSが音声をAppleのサーバーに送ることがあります
- **クラウドプロバイダ**: 文字起こしする音声と、読み上げや翻訳をするテキストは、選んだプロバイダ（OpenAI、Google、ElevenLabs、xAI）に送信され、各社のプライバシーポリシーに従って処理されます
- **APIキー**: macOSのキーチェーンに保存し、そのプロバイダにだけ送信します
- **テレメトリなし**: SpeechDockは使用データの収集・送信を行いません

## ガイド

| ページ | 内容 |
|------|----------|
| **[ホーム](https://yohasebe.github.io/speechdock/index_ja.html)** | 概要 |
| **[基本機能](https://yohasebe.github.io/speechdock/basics_ja.html)** | 文字起こし、読み上げ、字幕、フローティングマイク、翻訳、ショートカット、設定、トラブルシューティング |
| **[高度な機能](https://yohasebe.github.io/speechdock/advanced_ja.html)** | クラウドプロバイダ、APIキー、1Passwordの参照、ファイルの文字起こし、字幕の翻訳 |
| **[AppleScript](https://yohasebe.github.io/speechdock/applescript_ja.html)** | コマンド、プロパティ、例、エラーコード |

<p align="center">
  <img src="docs/images/architecture.png" alt="SpeechDock Architecture" width="720">
</p>

## ライセンス

Apache License 2.0 - 詳細は[LICENSE](LICENSE)を参照してください。

## 作者

長谷部陽一郎

## 開発を支援

SpeechDock は無料のオープンソースソフトウェアです。お役に立てていれば、開発の継続をご支援いただけると幸いです。

- [GitHub Sponsors](https://github.com/sponsors/yohasebe)
- [Buy Me a Coffee](https://buymeacoffee.com/yohasebe)
- [Ko-fi](https://ko-fi.com/yohasebe)

## コントリビュート

コントリビュートを歓迎します。GitHubでissueまたはプルリクエストを作成してください。ガイドラインは[CONTRIBUTING.md](CONTRIBUTING.md)にあります。


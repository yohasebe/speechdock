---
layout: default
title: 高度な機能
nav_exclude: true
search_exclude: true
lang: ja
---

<p align="right"><a href="advanced.html">English</a></p>

# SpeechDock — 高度な機能

このページでは、クラウドプロバイダとそのAPIキーを使う機能を説明します。これらは任意です。SpeechDockは、APIキーなしでも、macOSの音声認識と音声合成で使えます。

## APIキーの設定
{: #api-key-setup }

<figure>
  <img src="images/ja/settings-apikeys.svg" alt="API Keys Settings" style="max-width: 720px;">
  <figcaption>APIキー: クラウドプロバイダごとに 1 行</figcaption>
</figure>

クラウドプロバイダを使用するには、**設定** > **APIキー** を開き、プロバイダの横の **キーを追加...** をクリックしてください。

| プロバイダ | APIキーの取得 | 環境変数 |
|----------|-------------|---------------------|
| **OpenAI** | [OpenAI Platform](https://platform.openai.com/api-keys) | `OPENAI_API_KEY` |
| **Google Gemini** | [Google AI Studio](https://aistudio.google.com/apikey) | `GEMINI_API_KEY` |
| **ElevenLabs** | [ElevenLabs Settings](https://elevenlabs.io/app/settings/api-keys) | `ELEVENLABS_API_KEY` |
| **Grok (xAI)** | [xAI Console](https://console.x.ai/) | `XAI_API_KEY`（`GROK_API_KEY` も可） |

APIキーはmacOSのキーチェーンに保存されます。代わりに環境変数も使えます。Grok は古い名前の `GROK_API_KEY` も受け付けます。両方あるときは `XAI_API_KEY` を使います。設定画面で Grok のキーを保存すると `XAI_API_KEY` として保存し、古い名前で保存していた項目は削除します。

### 1Password の参照
{: #op-references }

キーそのものの代わりに、欄（または環境変数）に `op://Private/OpenAI/credential` のような 1Password の参照を書けます。SpeechDock は [1Password CLI](https://developer.1password.com/docs/cli/)（`op`）で読み込みます。`op` は `PATH`、`/opt/homebrew/bin`、`/usr/local/bin` から探します。

準備（SpeechDock を使う Mac ごとに必要です。1Password の設定が同期されても CLI は同期されません）:

1. CLI を入れます。1Password アプリとは別のもので、アプリだけでは足りません: `brew install --cask 1password-cli`
2. 1Password アプリの **設定** > **開発者** で **1Password CLI と連携** をオンにします。SpeechDock はこの連携を通して参照を読みます。オフのままだと、たいてい「サインインしていません」で失敗します。
3. キーを表示せずに参照を確かめるには、ターミナルで `op read "op://Private/OpenAI/credential" >/dev/null && echo OK` を実行します。

- **キーを追加...**（または **編集...**）をクリックし、参照をペーストします。すぐに 1Password から読み込み、読めたかどうかを表示します。**確認** と **保存** は、キーをプロバイダに送って使えるかを確かめます。それまでは何も送りません。手で入力した参照は、**確認** か **保存** を押したときに読み込みます。1Password でコピーした参照に付く引用符は取り除きます。
- キーチェーンに保存されるのは参照だけです。読み込んだ値は SpeechDock の終了までメモリにだけ置き、ディスクやログには書きません。
- 参照は、**設定** > **APIキー** を開いたときか、キーが初めて必要になったときに、まとめて読み込みます（承認は 1 回）。ログイン時などの起動だけでは承認を求めません。
- 読み込めなかったとき（op が無い、サインインしていない、承認しなかった、項目が無い）は、そのプロバイダはキー未設定として扱い、設定画面に理由を表示します。**読み直す** で再試行できます。承認しなかった場合は、このボタンを押すまで再び求めません。
- 参照から読み込んだキーをプロバイダが拒否したとき（HTTP 401 や 403）は、次にキーを使うときに 1 回だけ読み直します。
- SpeechDock は、1Password の署名がある `op` だけを起動します。署名を確認できないときは「1Password CLI（op）の署名を確認できません」となります。
- `op` は、ターミナルから使うときと同じく、macOS のプライバシー保護の上では `op` 自身として起動します（1Password のアプリと連携できるようにするため）。それができない macOS では「サインインしていません」となることがあります。

## 文字起こしのクラウドプロバイダ
{: #cloud-providers-for-transcription }

クラウドプロバイダは、それぞれ独自のリアルタイム文字起こしのモデルを持っています。

| プロバイダ | モデル | 備考 |
|----------|--------|----------|
| **OpenAI** | GPT Realtime Whisper、GPT Live Transcribe、GPT Transcribe | ファイルの文字起こしは GPT Transcribe |
| **Google Gemini** | Gemini 3.5 Transcribe Live、Gemini 3.8 Live | ファイルの文字起こしは Gemini 3.8 Flash |
| **ElevenLabs** | Scribe v3 Live | ファイルの文字起こしは Scribe v3 |
| **Grok** | Grok STT | ファイルの文字起こしは xAI Speech to Text API |

プロバイダは**設定** > **文字起こし**から選択できます。

## 読み上げのクラウドプロバイダ
{: #cloud-providers-for-speech }

クラウドプロバイダは、それぞれ独自の声を持っています。

| プロバイダ | モデル | 音声 |
|----------|--------|--------|
| **OpenAI** | GPT Audio 1.5 | alloy、ash、ballad、cedar、coral、echo、fable、marin、nova、onyx、sage、shimmer、verse |
| **Google Gemini** | Gemini 3.8 Flash TTS（既定）, Gemini 3.8 Flash-Lite TTS | 30の多言語音声（Zephyr、Kore、Puck など） |
| **ElevenLabs** | Eleven v3、Eleven Flash v2.5 | ElevenLabsのアカウントで使える声 |
| **Grok** | Grok TTS | eve、ara、rex、sal、leoなど26音声（25以上の言語を自動検出） |

OpenAI は本文を区切りごとに読み、最初の区切りができた時点で再生を始めます。区切りごとに本文と照合し、原文どおりに読まれなかった区切りは省いて、再生の終わりにパネルで知らせます。音声の保存では、すべての区切りが原文どおりに読まれる必要があります。照合にはモデルが返す文字起こしを使うため、小さな言い違いは見つけられないことがあります。

速度については、[再生と保存した音声の速度](#speed-of-playback-and-saved-audio)を参照してください。

### 音声タグ（表現マークアップ）

一部のプロバイダは、読み上げ（笑い声、ささやき、間など）を制御するインラインの音声タグをサポートしています。タグは読み上げのパネルのテキストに直接記述します。

| プロバイダ | インラインタグ | ラップタグ | 例 |
|----------|-------------|---------------|---------|
| **Gemini 3.8 TTS** | `[whispers]`、`[excited]`、`[sighs]`、`[laughs]`、`[sarcastic]`、`[crying]`、`[tired]` ほか | — | `Welcome! [excited] Let's go.` |
| **Grok TTS** | `[pause]`、`[long-pause]`、`[laugh]`、`[sigh]`、`[gulp]`、`[inhale]`、`[exhale]` | `<soft>`、`<loud>`、`<slow>`、`<fast>`、`<whisper>`、`<sing>` | `I have <whisper>a secret</whisper>.` |
| **ElevenLabs v3** | `[laughs]`、`[sighs]`、`[whispers]`、`[excited]`、`[tired]` ほか | — | `That was hilarious! [laughs]` |

読み上げのパネルの「…」メニューの **声の表情を付けるタグ** から、プロバイダの公式タグ一覧を開けます。

### 音声とモデルの選択

各プロバイダは異なる音声とモデルを提供しています。以下から選択できます：
- **設定** > **読み上げ**（永続的な設定）
- 読み上げのパネルの上部

### 音声出力デバイス

読み上げは、任意の音声出力デバイス（スピーカー、ヘッドフォン、仮想デバイス）で再生できます。**設定** > **読み上げ**、または読み上げのパネルの「…」メニューから選択してください。

## 音声ファイルの文字起こし
{: #audio-file-transcription }

<figure>
  <img src="images/ja/file-transcription.svg" alt="File Transcription" style="max-width: 720px;">
  <figcaption>音声ファイルを文字起こしのパネルにドロップします</figcaption>
</figure>

音声ファイルは、クラウドプロバイダ、またはmacOS 26以降のmacOSで文字起こしできます。

| プロバイダ | 受け付ける形式 | 最大サイズ | 最大長 | API |
|----------|---------|----------|--------------|-----|
| **macOS**（26+） | MP3、WAV、M4A、AAC、AIFF、WebM、OGG、FLAC、MP4 | 100 MB | 無制限 | SpeechAnalyzer（必要に応じてシステム音声認識へ切り替え） |
| **OpenAI** | MP3、WAV、M4A、WebM、OGG、FLAC、MP4 | 25 MB | 無制限 | GPT Transcribe |
| **Gemini** | MP3、WAV、M4A、AAC、AIFF、WebM、OGG、FLAC、MP4 | 14 MB | 約10分 | generateContent |
| **ElevenLabs** | MP3、WAV、M4A、AAC、AIFF、WebM、OGG、FLAC、MP4 | 25 MB | 約2時間 | Scribe v3 |
| **Grok** | MP3、WAV、M4A、AAC、WebM、OGG、FLAC、MP4 | 100 MB | 無制限 | xAI Speech to Text |

表の形式は、ファイルの選択とドロップで受け付けるものです。実際に読み込めるかは、プロバイダにもよります。macOSのファイル文字起こしにはmacOS 26以降が必要で、APIキーは不要です。SpeechAnalyzer対応言語はデバイス上で処理し、代替の音声認識ではAppleのサーバーとインターネット接続を使用する場合があります。

### 文字起こしの方法

**ドラッグ＆ドロップ**: 音声ファイルを文字起こしのパネルのテキストエリアにドラッグします。

**メニューバー**: メニューバーのメニューで **音声ファイルを文字起こし...** を選択します。

**音声ファイルを文字起こし...** にポインタを重ねると、現在のプロバイダが対応する形式と制限が表示されます。

## 外部プロバイダによる翻訳
{: #translation-with-external-providers }

macOSの翻訳はMac上で行い、約18言語に対応し、macOS 26が必要です。クラウドプロバイダは、[言語の選択](#language-selection)に挙げた25言語のどれにも翻訳でき、macOS 14以降で使えます。

### 翻訳プロバイダとモデル

| プロバイダ | モデル | 備考 |
|----------|--------|-------|
| **macOS**（デフォルト） | System | オンデバイス、APIキー不要、macOS 26以降 |
| **OpenAI** | GPT-5.4 Mini（デフォルト）、GPT-6 Luna | APIキー |
| **Gemini** | Gemini 3.5 Flash Lite（デフォルト）、Gemini 3.1 Pro | APIキー |
| **Grok** | Grok 4.20 Fast（デフォルト）、Grok 4.7 | APIキー |

### 翻訳プロバイダの切り替え

- **設定** > **翻訳**
- **パネル**: 翻訳のボタンの横の矢印から、**プロバイダ** と **モデル** を選択

### 翻訳プロバイダの選択

翻訳プロバイダは、文字起こしや読み上げのプロバイダとは別に設定します。それらを変更しても、翻訳プロバイダは変わりません。設定、または翻訳のボタンの横の矢印から選択してください。

保存した翻訳プロバイダが使えない場合は、パネルと字幕は利用可能な別のプロバイダを使います。翻訳のボタンにその名前が出て、「API キー未設定」などの理由はメニューで確認できます。保存したプロバイダの設定は維持します。

## 字幕の翻訳
{: #subtitle-translation }

字幕は、話しながらリアルタイムで翻訳できます。これはすべての音声ソース（マイク、システム音声、アプリ音声）で動作します。

### 動作の仕組み

1. 字幕を表示（`Ctrl + Option + S`）
2. 字幕の上部の翻訳アイコンをクリックして、翻訳をオンにする。アイコンをクリックできない場合は、先にその横で、文字起こしの言語と違う翻訳先を選んでからクリックする
3. 翻訳がオンになると、アイコンの横でプロバイダと翻訳先の言語を変えられる
4. 録音を開始する。話している間、原文の代わりに訳文が表示される。両方を見るには、**設定** > **翻訳** > **訳文の上に原文を表示** をオンにする

### 字幕用翻訳プロバイダ

| プロバイダ | 文字起こしの最後の更新からの待ち時間 |
|----------|----------|
| **macOS** | 200 ms |
| **OpenAI** | 400 ms |
| **Gemini** | 350 ms |
| **Grok** | 350 ms |

字幕の翻訳は、パネルで選んだモデルにかかわらず、各プロバイダの既定のモデルを使います。

### 機能

- **キャッシュ**: 一度翻訳したフレーズはキャッシュから取り出す（最大200エントリ）
- **文脈**: クラウドプロバイダには、直前の文を文脈として渡す
- **確定した文**: 認識が確定した文には、表の待ち時間を適用しない
- **共通の設定**: プロバイダと翻訳先の言語は、字幕とパネルで共通

### 制限事項

- 翻訳は文字起こしのみのモードと比較していくらかの遅延を追加
- クラウドプロバイダはAPIキーとインターネット接続が必要
- macOSプロバイダはmacOS 26以降とダウンロード済みの言語パックが必要

## 言語の選択
{: #language-selection }

クラウドの文字起こしは、言語を自動で判別するか、選んだ言語を使います。macOS の文字起こしでは言語を選びます（初期値は Mac の言語）。クラウドの読み上げは本文から言語を判別し、ElevenLabs と Grok では選ぶこともできます。

選べる言語（翻訳先も同じ）: 英語、日本語、中国語、韓国語、スペイン語、フランス語、ドイツ語、イタリア語、ポルトガル語、ロシア語、アラビア語、ヒンディー語、オランダ語、ポーランド語、トルコ語、インドネシア語、ベトナム語、タイ語、ベンガル語、グジャラート語、カンナダ語、マラヤーラム語、マラーティー語、タミル語、テルグ語。実際に使える言語はプロバイダによります。

## 再生と保存した音声の速度
{: #speed-of-playback-and-saved-audio }

速度は、設定と読み上げパネルでは0.5〜2.0倍、AppleScriptの `tts speed` プロパティでは0.25〜4.0で指定します。再生中にも変えられます。

| プロバイダ | 再生 | 保存した音声 |
|----------|----------|-------------|
| macOS | 選んだ速度 | 選んだ速度 |
| OpenAI、Gemini、ElevenLabs、Grok | 選んだ速度 | 元の速さ |

Grokでは、本文を `<slow>...</slow>` や `<fast>...</fast>` で囲むこともできます。


## プライバシーに関する考慮事項
{: #privacy-considerations }

クラウドプロバイダを使用する場合：
- 文字起こしする音声と、読み上げや翻訳をするテキストは、処理のために各プロバイダのAPIに送信されます
- 各プロバイダには独自のプライバシーポリシーとデータ保持規則があります
- macOSの読み上げと翻訳はMac上で処理します。macOSの音声認識は、macOS 26以降ではMac上で処理します。macOS 14・15の場合と、ファイルの文字起こしがシステムの認識に切り替わった場合は、macOSが音声をAppleのサーバーに送ることがあります
- APIキーはmacOSキーチェーンに保存され、プロバイダ間で共有されることはありません


### パネル・ファイル・アクセシビリティ

フローティングマイクは支援技術による押下に対応し、初回に使い方を表示します。「視差効果を減らす」では脈動を止めます。パネルの背景は不透明です。

音声ファイルの文字起こしは既存の本文に追記し、認識結果が空なら本文を変えません。選択・ドロップの対応形式はMP3、WAV、M4A、AAC、AIFF/AIF、WebM、OGG、FLAC、MP4です（OpenAIではAACとAIFF/AIF、GrokではAIFF/AIFを除く）。デコード可能な形式はプロバイダにも依存します。macOSのローカル処理は最大100 MB・長さの上限なしです。クラウドでは表示されたサイズ制限に従ってください。音声認識が言語モデルを初めて取得する間は、本文とは別に進捗を表示し、取り消せます。

字幕の停止は録音だけを止め、本文を表示したままにします。字幕を消す場合は閉じる操作を使います。警告・保存画面は操作中の窓のシートとして表示し、画面構成が変わったときは窓を表示可能な範囲へ戻します。自動ペーストを確認できない場合はコピー済みと案内し、テキストをクリップボードに残します。ショートカットの登録失敗やパネル内の重複は設定画面に表示します。

### Spacesと全画面

字幕、フローティングマイクとそのテキスト、コマンドパレット、メニューは、呼び出したSpaceに表示し、他アプリの全画面にも重ねて使えます。すべてのSpaceに常駐はしません。別のSpaceで使う場合はツールを再度呼び出してください。入力用の文字起こしと読み上げのパネルはSpeechDockをアクティブにしてDockアイコンを表示するため、他アプリの全画面から開くと通常のデスクトップSpaceへ移ります。設定画面はmacOSの通常のウインドウ動作に従います。OCRはScreenCaptureKitで選択範囲を取得します。

---

**前へ**: [基本機能](basics_ja.md) | **次へ**: [AppleScript自動化](applescript_ja.md)

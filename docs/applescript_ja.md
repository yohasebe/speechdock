---
layout: default
title: AppleScript
nav_exclude: true
search_exclude: true
lang: ja
---

<p align="right"><a href="applescript.html">English</a></p>

# SpeechDock — AppleScript自動化

SpeechDockはTTS、STT、翻訳機能をAppleScript経由で公開しており、Script Editor、Automator、ショートカット、その他のスクリプト対応アプリケーションからの自動化が可能です。

## はじめに

1. SpeechDockを起動します（メニューバーで実行中である必要があります）
2. **Script Editor**を開きます（アプリケーション > ユーティリティ > Script Editor）
3. 用語説明を確認します：**ファイル** > **用語説明を開く...** > **SpeechDock**を選択

すべてのコマンドは `tell application "SpeechDock"` を通じて送信します。

## コマンド

### speak text

指定されたテキストを現在のTTSプロバイダと音声で読み上げます。読み上げのパネルは開かず、パネルの文章も変わりません。フローティングマイクが録音中かペースト中の間はエラー1024を返します。

```applescript
tell application "SpeechDock"
    speak text "Hello, world!"
end tell
```

### stop speaking

現在のTTS再生を停止します。

```applescript
tell application "SpeechDock"
    stop speaking
end tell
```

### pause speaking

現在のTTS再生を一時停止します。現在読み上げ中でない場合はエラー1011を返します。

```applescript
tell application "SpeechDock"
    pause speaking
end tell
```

### resume speaking

一時停止中のTTS再生を再開します。現在一時停止中でない場合はエラー1012を、本文を翻訳中または保存中の場合はエラー1024を返します。

```applescript
tell application "SpeechDock"
    resume speaking
end tell
```

### save audio

テキストを音声ファイルに合成します。成功時は保存されたファイルパスを返します。

```applescript
tell application "SpeechDock"
    set savedPath to save audio "This is a test sentence for audio synthesis." to file "/tmp/output.m4a"
end tell
```

- 親ディレクトリが存在する必要があります
- ファイルの拡張子で形式が決まります。`.m4a`、`.wav`、`.aiff`、`.aif`、`.caf`はどのプロバイダでも使え、`.mp3`はMP3を出力するプロバイダ（OpenAI、ElevenLabs、Grok）でのみ使えます。ほかの拡張子や、macOS・Geminiでの`.mp3`は、エラー1015を返します
- このコマンドは合成が完了するまでブロックします

### translate

テキストを指定された言語に翻訳します。翻訳されたテキストを返します。

```applescript
tell application "SpeechDock"
    set result to translate "Good morning, how are you?" to "Japanese"
    -- result: "おはようございます、お元気ですか？"
end tell
```

- 言語名は大文字小文字を区別しません
- 英語名（例：「Japanese」）またはネイティブ名（例：「日本語」）を受け付けます
- 現在選択されている翻訳プロバイダを使用します
- このコマンドは翻訳が完了するまでブロックします

**対応言語**: English、Japanese、Chinese、Korean、Spanish、French、German、Italian、Portuguese、Russian、Arabic、Hindi、Dutch、Polish、Turkish、Indonesian、Vietnamese、Thai、Bengali、Gujarati、Kannada、Malayalam、Marathi、Tamil、Telugu

### transcribe file

音声ファイルをテキストに文字起こしします。文字起こしされたテキストを返します。

```applescript
tell application "SpeechDock"
    set result to transcribe file "/path/to/recording.mp3"
end tell
```

- 対応STTプロバイダ（OpenAI、Gemini、ElevenLabs、Grok、またはmacOS 26+）が必要です
- 対応形式と制限については[音声ファイルの文字起こし](advanced_ja.md#audio-file-transcription)を参照してください
- このコマンドは文字起こしが完了するまでブロックします

### copy to clipboard

指定されたテキストをシステムクリップボードにコピーします。

```applescript
tell application "SpeechDock"
    copy to clipboard "Text to copy"
end tell
```

### paste text

ペースト先の入力欄で結果を確認できた場合は `"inserted"`、確認できない場合は `"copied to clipboard"` を返します。後者はコピー済みとして案内し、手動でペーストできます。クリップボードへの書き込み自体に失敗した場合はエラーになります。

指定されたテキストを最前面のアプリケーションにペーストします（Cmd+Vをシミュレート）。

```applescript
tell application "SpeechDock"
    paste text "Text to paste into the active app"
end tell
```

- このコマンドはペースト操作が完了するまでブロックします
- ペーストには「システムとアプリの保護の上書き」の許可が必要です（macOS 27.3 より前は「アクセシビリティ」）。許可がなければ、テキストをコピーして `"copied to clipboard"` を返します
- `"copied to clipboard"` が返ったときは、二重に入力しないよう、ペースト先の入力欄を確かめてからペーストし直してください

### show shortcuts

コマンドパレットを開きます。開いているときは閉じます。

```applescript
tell application "SpeechDock"
    show shortcuts
end tell
```

パレットでは、1つのキーで機能を実行できます。外側をクリックするかEscapeキーを押すと閉じます。

### start quick transcription

フローティングマイクボタンを使用してクイック文字起こしを開始します。非表示の場合はボタンを表示します。

```applescript
tell application "SpeechDock"
    start quick transcription
end tell
```

すでに録音や文字起こしが動いている場合はエラー1024を返します。

### stop quick transcription

クイック文字起こしを停止し、文字起こしされたテキストを返します。

```applescript
tell application "SpeechDock"
    set result to stop quick transcription
    -- resultには文字起こしされたテキストが含まれます
end tell
```

最終認識を待ってから最新のテキストを返します（クラウドおよび旧システム認識の最終結果待機は最大1.5秒）。テキストがなければ空文字列、クイック文字起こしが録音中でなければエラー1026を返します。

録音を止めると、録音開始時に使っていたアプリへのペーストも試みます。`stop quick transcription` はその処理を待って文字起こし結果を返します。返り値からペーストの成否は分かりません。

### toggle quick transcription

クイック文字起こしの録音のオン/オフを切り替えます。

```applescript
tell application "SpeechDock"
    toggle quick transcription
end tell
```

録音中でない場合は録音を開始します。録音中の場合は停止し、録音開始時に使っていたアプリへ文字起こしされたテキストのペーストを試みます。ほかの録音や文字起こしが動いている間はエラー1024を返します。

### パネル・字幕・OCRの操作

`show stt panel`、`toggle stt panel`、`show tts panel`、`toggle tts panel`、`start ocr` は、フローティングマイクが録音中かペースト中の間はエラー1024を返します。

| コマンド | 動作 |
|---|---|
| `show quick transcription` | 録音を開始せずにマイクボタンを表示 |
| `show stt panel` | 文字起こしのパネルを開く際はTTSを停止し、自動録音設定に従う。既に開いていれば本文と録音状態を保持 |
| `toggle stt panel` | 表示中なら録音を止めて閉じ、非表示なら録音せず開く |
| `hide stt panel` | 録音・ファイル文字起こしを止めて閉じる。閉じていれば何もしない |
| `show tts panel` | テキスト入力用の読み上げのパネルを表示し、文字起こしを止める。読み上げは始めない。既に開いていれば本文を保持 |
| `toggle tts panel` | 表示中なら読み上げを止めて閉じ、非表示なら読み上げず開く |
| `hide tts panel` | 読み上げ・音声生成を止めて閉じる。閉じていれば何もしない |
| `hide subtitle` | 録音を止めて字幕を閉じる。非表示なら何もしない |
| `show subtitle` | 字幕を有効にし、停止中なら録音を開始。上端のつまみで移動 |
| `toggle subtitle` | 字幕の表示・非表示を切り替え |
| `start ocr` | 領域選択を開始し、認識テキストを読み上げのパネルへ送る |

`toggle stt panel` と `toggle tts panel` は録音・読み上げを開始しません。表示の冪等な操作には `show` と `hide` の対を使えます。`show tts panel` は開く際にSTTを止めますが、読み上げは開始しません。`show subtitle` は録音も開始します。字幕の停止ボタンは録音だけを止め、字幕表示を残します。

## プロパティ

`application`オブジェクトのプロパティを通じてアプリケーション設定の読み取りと書き込みができます。

### tts provider（読み取り/書き込み）

現在のTTSプロバイダ。有効な値：`"macOS"`、`"OpenAI"`、`"Gemini"`、`"ElevenLabs"`、`"Grok"`

```applescript
tell application "SpeechDock"
    set tts provider to "OpenAI"
    get tts provider
    -- "OpenAI"
end tell
```

無効な値を設定すると、警告なく無視されます。

### tts voice（読み取り/書き込み）

現在のTTSの声。プロバイダでの識別子で指定します。設定に表示される名前とは違うことがあります。たとえば、macOSでは `Kyoko`、OpenAIでは `nova`、Grokでは `eve`、ElevenLabsでは声のIDです。値を調べるには、設定で声を選び、同じプロバイダで `tts voice` を読んでください。

```applescript
tell application "SpeechDock"
    set tts provider to "OpenAI"
    set tts voice to "alloy"
    get tts voice
end tell
```

### tts speed（読み取り/書き込み）

TTS再生速度（0.25〜4.0、デフォルト1.0）。この範囲外の値はクランプされます。

```applescript
tell application "SpeechDock"
    set tts speed to 1.5
    get tts speed
    -- 1.5
end tell
```

### stt provider（読み取り/書き込み）

現在のSTTプロバイダ。有効な値：`"macOS"`、`"OpenAI"`、`"Gemini"`、`"ElevenLabs"`、`"Grok"`

```applescript
tell application "SpeechDock"
    set stt provider to "Gemini"
end tell
```

### translation provider（読み取り/書き込み）

現在の翻訳プロバイダ。有効な値：`"macOS"`、`"OpenAI"`、`"Gemini"`、`"Grok"`

```applescript
tell application "SpeechDock"
    set translation provider to "OpenAI"
end tell
```

### is speaking（読み取り専用）

TTSが現在読み上げ中または一時停止中かどうか。音声を生成している間は偽です。`speak text` の直後に偽でも、読み上げが終わったとは限りません。

```applescript
tell application "SpeechDock"
    if is speaking then
        stop speaking
    end if
end tell
```

### is recording（読み取り専用）

STTが録音中、または録音の準備中かどうか。

```applescript
tell application "SpeechDock"
    get is recording
    -- false
end tell
```

### quick transcription visible（読み取り/書き込み）

クイック文字起こし用のフローティングマイクボタンが表示されているかどうか。

```applescript
tell application "SpeechDock"
    set quick transcription visible to true  -- ボタンを表示
    get quick transcription visible
    -- true
end tell
```

## 使用例

### 翻訳して読み上げる

```applescript
tell application "SpeechDock"
    set tts provider to "OpenAI"
    set tts speed to 0.9
    set translation provider to "OpenAI"

    set translated to translate "The weather is beautiful today." to "French"
    speak text translated
end tell
```

### 複数言語にバッチ翻訳

```applescript
tell application "SpeechDock"
    set sourceText to "Hello, welcome to SpeechDock!"
    set languages to {"Japanese", "French", "German", "Spanish"}

    repeat with lang in languages
        set result to translate sourceText to lang
        log lang & ": " & result
    end repeat
end tell
```

### 文字起こしして翻訳

```applescript
tell application "SpeechDock"
    set stt provider to "OpenAI"
    set translation provider to "OpenAI"

    set transcription to transcribe file "/path/to/meeting.mp3"
    set translated to translate transcription to "English"

    copy to clipboard translated
end tell
```

### 複数の速度で音声を保存

macOSの音声合成では速度が保存音声にも反映されます。クラウドのプロバイダでは、速度変更は再生時のみです。

```applescript
tell application "SpeechDock"
    set tts provider to "macOS"
    set tts voice to ""

    set speeds to {0.8, 1.0, 1.2, 1.5}
    set textToSpeak to "This is a speed comparison test for text to speech."

    repeat with spd in speeds
        set tts speed to spd
        save audio textToSpeak to file ("/tmp/speed_" & spd & ".m4a")
    end repeat
end tell
```

### エラー処理

```applescript
tell application "SpeechDock"
    try
        set result to transcribe file "/nonexistent/file.mp3"
    on error errMsg number errNum
        if errNum is 1021 then
            display dialog "ファイルが見つかりません: " & errMsg
        else if errNum is 1020 then
            display dialog "このプロバイダはファイル文字起こしに対応していません。OpenAI、Gemini、ElevenLabs、またはGrokに切り替えてください。"
        else
            display dialog "エラー " & errNum & ": " & errMsg
        end if
    end try
end tell
```

### 操作前に状態を確認

```applescript
tell application "SpeechDock"
    if is speaking then
        stop speaking
        delay 0.5
    end if

    if is recording then
        display dialog "録音中です。ファイル文字起こしはできません。"
    else
        set result to transcribe file "/path/to/audio.mp3"
        speak text result
    end if
end tell
```

### クイック文字起こしワークフロー

録音を止めると、録音開始時に使っていたアプリへのペーストも試みます。そのため、スクリプトが結果を使うのとは別に、元の文章がそのアプリに入ることがあります。

```applescript
tell application "SpeechDock"
    -- フローティングマイクボタンを表示
    set quick transcription visible to true

    -- 録音を開始
    start quick transcription

    -- ユーザーが話し終わるのを待つ（またはタイマーを使用）
    delay 5

    -- 停止して文字起こしされたテキストを取得
    set transcribedText to stop quick transcription

    -- 結果を翻訳して読み上げ
    if transcribedText is not "" then
        set translated to translate transcribedText to "Japanese"
        speak text translated
    end if
end tell
```

## エラーコード

すべてのエラーには、問題と解決方法を説明する人間が読めるメッセージが含まれています。

### 一般（1000〜1009）

| コード | 説明 |
|------|-------------|
| 1002 | アプリの初期化待ちがタイムアウトしました |

### TTS（1010〜1019）

| コード | 説明 |
|------|-------------|
| 1010 | 空のテキストが指定されました |
| 1011 | 現在読み上げ中ではありません（一時停止できません） |
| 1012 | 現在一時停止中ではありません（再開できません） |
| 1015 | 保存パスが無効、未対応の拡張子、またはMP3を出力しないプロバイダでの`.mp3`の指定 |
| 1016 | 保存ディレクトリが存在しません |
| 1017 | 保存操作に失敗しました |

### STT（1020〜1029）

| コード | 説明 |
|------|-------------|
| 1020 | このプロバイダはファイル文字起こしに対応していません |
| 1021 | 音声ファイルが見つかりません |
| 1022 | サポートされていない音声形式 |
| 1023 | ファイルがプロバイダの制限を超えています |
| 1024 | 録音や文字起こしがすでに動いています。または、再開する本文を翻訳中か保存中です |
| 1025 | 文字起こしに失敗しました |
| 1026 | クイック文字起こしが録音中ではありません（停止できません） |

### 翻訳（1030〜1039）

| コード | 説明 |
|------|-------------|
| 1030 | 空のテキストが指定されました |
| 1031 | 無効または不明な言語名 |
| 1032 | 翻訳に失敗しました |

### プロバイダ/設定（1040〜1049）

| コード | 説明 |
|------|-------------|
| 1043 | APIキーが設定されていません（メッセージには環境変数名が含まれます） |

### クリップボード（1050〜1059）

| コード | 説明 |
|------|-------------|
| 1050 | 空のテキストが指定されました |
| -10000 | テキストをクリップボードに書き込めませんでした |

## 注意事項

- **ヘッドレス操作**: `speak text`や`save audio`などのコマンドはパネルを開かずに動作します。
- **ブロッキングコマンド**: `save audio`、`translate`、`transcribe file`、`paste text`、`stop quick transcription`は完了するまでAppleScriptの呼び出し元をブロックします。
- **プロバイダの永続化**: AppleScript経由でプロバイダを設定すると、セッション間で永続化されます（設定で変更するのと同じ）。
- **APIキー**: クラウドプロバイダのコマンドを使用する前に、APIキーが設定されていることを確認してください。エラー1043は設定すべき環境変数を示します。

---

**前へ**: [高度な機能](advanced_ja.md)

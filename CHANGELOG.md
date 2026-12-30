# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.1] - 2026-12-30

### Changed
- The transcription panel shows the text replacement rules applied as soon as a recording stops, and underlines what they replaced; pointing at it shows the original.
- The text shown under the floating mic has a Stop button.

### Fixed
- When an API key cannot be saved or removed, the message gives the reason from the keychain.
- The API key sheet keeps its size while a key is read and checked.
- The transcription panel comes back when the subtitles close, also after the setting that hides it was changed meanwhile; the speech panel is no longer hidden.
- The Subtitles menu item is checked only while subtitles are on the screen, and `hide subtitle` leaves a recording alone when they are not.
- Settings say when the chosen transcription language is detected from the speech instead, and subtitle translation can then be turned on for that language.
- The Translate subtitles switch in Settings is unavailable, with the reason, when it cannot be turned on.
- Text pasted by the floating mic gets the text replacement rules.
- The floating mic no longer pastes the text of the transcription panel before its own.
- The subtitles no longer block clicks above and below their box.
- The subtitle box has an edge and a larger handle, so that it can be found and moved on a dark screen.
- `show stt panel` and `toggle stt panel` return error 1024 when the panel cannot open.

### Removed
- The Automatic Stop settings for OpenAI and Gemini transcription, which had no effect, are removed.

## [0.3.0] - 2026-12-30

### Added
- A command palette (Control-Option-/) runs the main features from the keyboard with one key each, without leaving the app in use.

### Changed
- The transcription panel and the floating mic say when to start speaking.
- The command palette replaces the shortcut list; press ? in the palette to see all shortcuts.
- Speaking the selection or text on screen cannot be started during a transcription, which it used to end.
- The transcription panel pastes into the front window of the app you were using unless you choose another.
- Settings > API Keys reads a pasted 1Password reference right away, says when it is waiting for 1Password, and can be cancelled meanwhile; a key is sent to its provider only when you click Check or Save.
- Settings > API Keys says when an environment variable is used instead of a saved key, and the saved key can be removed.
- Removing the key of the service in use switches transcription or speech to macOS.
- AppleScript's `is recording` is true while a recording is getting ready.
- The speech panel plays the audio it already made when the same text is spoken again with the same settings, without generating it again.
- Status and error messages in the transcription and speech panels appear over the text instead of moving it, and errors can be closed.
- The speech panel's buttons stay in place, dimmed, while it speaks.
- Settings > Speech offers the language for Grok as well as ElevenLabs.
- ElevenLabs audio is saved at its original speed, like OpenAI, Gemini and Grok; the chosen speed applies to playback.

### Fixed
- SpeechDock no longer keeps a processor core busy while it is idle.
- Words spoken right after starting a transcription are no longer lost while speech recognition gets ready or connects.
- Speak Selected Text also speaks text selected in SpeechDock's own panels.
- Text read from the screen no longer ends a recording started while it was being read; it appears when the speech panel opens next.
- Hiding the transcription panel from AppleScript stops a recording that is still getting ready.
- Saving or removing an API key shows in Settings and in the panels at once.
- ElevenLabs voices are fetched again after the ElevenLabs key changes, and a failed refresh is marked.
- Speak Text on Screen says when no text was found.
- Output devices connected while a speech panel or the speech settings are open appear in the list.
- Settings > Shortcuts drops the warning about a macOS shortcut once it is turned off in System Settings.
- Cancelling a 1Password check ends the request to 1Password.
- Reading a large audio file no longer holds up the window.
- macOS speech is played at the chosen speed; it used to be faster or slower than chosen at any speed but 1×.
- macOS speech on a chosen audio output is no longer cut off before its end.
- The speech panel shows that macOS speech is being generated instead of standing still until it starts.
- A speed changed in Settings or by AppleScript applies to the speech being played.
- Resuming paused speech after translating the text or changing the voice speaks the text and voice shown, from the start.
- The speech panel does not speak or save a text while it is being translated, and a failed save leaves speech under way as it is.

## [0.2.0] - 2026-12-29

### Added
- Settings > Transcription sets how many transcriptions the history keeps, from none to 100; new installations keep 25.
- The history menu groups transcriptions by day and shows their times, and deleting the history asks first.
- The subtitles have a button that starts and stops a recording.
- Settings > Shortcuts names shortcuts that macOS also uses.
- Text left unsaved in a panel comes back the next time it opens when another feature closed the panel.

### Changed
- The menu bar item opens a standard macOS menu, with separate items for recording with the floating mic and for showing it.
- The transcription and speech panels are redesigned with one layout: settings at the top, a round record or play button at the bottom centre, and less used actions in the "…" menu.
- The paste button names the app it pastes into, and pasting asks for another destination when the chosen window has closed.
- The paste button appears only when SpeechDock is allowed to control other apps; otherwise Copy is the main button, and the "…" menu leads to the permission.
- The transcription panel shows a waveform, the elapsed time and the audio source while recording.
- Settings are regrouped: General holds when panels stay in front, text size, launch at login and permissions, and each API key is one row.
- The panels, Settings, subtitles, floating mic and shortcut list share the same colours, icons and wording in all six languages.
- Panels stay in front of other apps only during a transcription or speech; Settings > General can keep them in front always or never, and this replaces the panel window style.
- The default transcription shortcut is Control-Option-R instead of Command-Shift-Space, which macOS also uses; if you have changed any shortcut, yours stay as they are.
- macOS transcription needs a chosen language and starts with the language of your Mac.
- The translate button names the provider when it differs from the one you chose.

### Fixed
- Japanese and Chinese transcriptions no longer have spaces between sentences.
- Opening Settings no longer switches the audio input from an app or the Mac back to the microphone.
- A transcription opened from the history over text in the panel can be undone with Command-Z, and cannot be opened while recording.
- A message says when text could not be copied, and the transcription panel stays open with the text.
- Hiding the floating mic during a recording in the panel no longer pastes the text into another app.
- Closing the panel cancels a file transcription, so its result no longer appears in other text.
- Recording while a translation is shown adds to the original text.
- Reading text aloud or from the screen waits until the floating mic has pasted its text instead of discarding it.
- The floating mic pastes only into the app it was started from, and leaves the text on the clipboard when another app is in front.
- The transcription panel pastes only into the app named on its button, and leaves the text on the clipboard when that app is not in front.
- A history file that cannot be read is set aside instead of being overwritten, until the history is deleted or turned off.
- Cancelling a screen text selection brings the speech panel and its text back.
- A transcription that cannot be written to the history is reported and stays in the panel.
- AppleScript reports an error when a quick transcription cannot start because another transcription is running.
- The text-to-speech shortcut stops speech that is still being prepared.
- Closing subtitles after a recording no longer saves it to the history twice.

## [0.1.43] - 2026-12-25

### Changed
- Permission to control other apps is shown as optional, like the others, and the menu no longer highlights missing access to other apps or Screen Recording.
- Without that permission, inserting text explains it once per launch and leaves the text on the clipboard with a notice that it was not pasted, and the empty text-to-speech panel says where to allow reading selected text.

### Fixed
- The menu bar icon stays readable on any menu bar colour while recording or speaking: it keeps the menu bar's black or white and shows a red or blue dot.
- The Allow and Open Settings buttons in the permission setup appear in the selected language.
- When a cloud service is busy or failing, the panels show the translated explanation instead of the service's raw answer.
- The remaining error messages in the panels, such as a lost connection or a recording that could not start, are translated and say what to do.
- Saving audio again right after cancelling a save keeps showing the save in progress.

## [0.1.42] - 2026-12-25

### Changed
- OpenAI text to speech uses GPT Audio 1.5 with the same 13 voices; a saved GPT-4o Mini TTS selection moves to it, and OpenAI charges more per minute for it.
- On macOS 27.3 and later, the permission setup shows the new permission name, System & App Protection Override, and tells you when only some apps are allowed.

### Fixed
- OpenAI translation asks OpenAI not to store the text, whatever the logging setting of your OpenAI project.
- On macOS 27.3 and later, inserting text into an app you have not allowed, or reading its selected text, asks for access to that app.
- The word count in the speech panels counts words in Japanese, Chinese and other text written without spaces.
- Texts that still appeared in English are translated: the input and output device names in the speech panels and Settings, the macOS voice and model names, the subtitle position, the speed hints, the OCR selection instructions and the floating mic button's spoken state.
- Error messages in the panels no longer begin with an English label, and the messages for a busy or failing service are translated.
- The translation controls say that an API key could not be read, instead of not set, when access to 1Password was not approved.
- Check for Updates... in the menu is the same size as the other actions.

## [0.1.41] - 2026-11-27

### Added
- Grok transcribes audio files (MP3, WAV, M4A, AAC, OGG, FLAC, WebM, MP4; up to 100 MB).

### Changed
- ElevenLabs real-time transcription uses Scribe v3 Live, and file transcription uses Scribe v3.
- Grok translation offers Grok 4.20 Fast (default) and Grok 4.7, which replaces Grok 4.20 Fast (Reasoning); a saved Grok 4.20 Fast (Reasoning) selection moves to Grok 4.20 Fast.
- Text in the menu, Settings, panels and overlays is at least 12 pt, with icons beside text sized to match. The panel text size can no longer be set below 12 pt; a smaller saved size is raised to 12 pt. The About API Keys heading is translated.
- Both speech panels use the same larger icons for Close and the status, and larger click areas for Close and the text size, spell check and clear controls.
- The menu shows action names larger than its section headings and descriptions, and the Target and Paste controls in the transcription panel match the size of the other actions.
- In Settings, sub-headings stand out from their descriptions, and where an API key comes from is shown in neutral colours; a provider without a key no longer looks like a warning.
- Texts that still appeared in English are translated, including the permission labels, the floating mic menu, save and file errors, and the shortcut overlay's section and action names.
- The translate button's tooltip says how many characters it needs, the OCR button's tooltip shows the current shortcut, and the floating mic menu's Hide Button reads Hide Mic Button.
- Status, shortcut and permission badges in the menu and Settings share one size and corner radius.

### Fixed
- API key fields accept a 1Password reference in quotes, as 1Password's Copy Secret Reference gives it.
- Settings > API Keys shows a saved 1Password reference by its 1Password status, names the button Save Reference for a reference, saves on Return, and keeps the reason for a failed save on screen. Its messages and provider descriptions appear in the selected language.
- Clearing the transcription panel with the eraser button also clears the text that a file transcription adds to, stops a running translation (one still waiting for API key access does not send the text), and ignores late results from the stopped recording; the cleared text no longer comes back.
- Settings comes in front of the floating speech panels while you use it. The panels float above other apps again when you click one or switch to another app.
- Opening the text-to-speech panel from the menu while the transcription panel is in front no longer plays the system alert sound.
- The transcription panel opens with the cursor in its text area instead of keyboard focus on Close.
- Text-to-speech starts when an audio output device is chosen in Settings. With a chosen device, macOS voices, Gemini, Grok, and OpenAI and ElevenLabs speech that is not streamed failed to start.
- macOS voices read a language without a preset voice, such as Vietnamese, with an installed voice for that language (Premium first, then Enhanced) instead of the system voice.
- Subtitle translation with Gemini shows each line sooner.
- The menu's microphone warning asks for microphone access when SpeechDock has not asked yet, and the menu's permission warnings appear in the selected language.
- While an API key is being checked, its field and Remove are locked, and a check that finishes after a newer save or remove (for example in a reopened Settings window) no longer overwrites it.
- An invalid API key is reported in the selected language.
- Subtitle translation keeps translating new lines after a recording is restarted while a translation is still in progress.
- Streamed speech (OpenAI and ElevenLabs) stops with a message when a change of audio output stops playback, instead of staying in the speaking state.

## [0.1.40] - 2026-10-24

### Added
- API key fields and environment variables accept 1Password references (`op://vault/item/field`), read with the 1Password CLI when Settings opens or a key is first needed. Only the reference is stored; the value stays in memory.

### Changed
- Gemini real-time transcription uses Gemini 3.5 Transcribe Live (default) or Gemini 3.8 Live, and file transcription uses Gemini 3.8 Flash.
- OpenAI real-time transcription offers GPT Realtime Whisper (default), GPT Live Transcribe and GPT Transcribe, and file transcription uses GPT Transcribe. Translation offers GPT-5.4 Mini (default) and GPT-6 Luna for OpenAI, and Gemini 3.5 Flash Lite (default) and Gemini 3.1 Pro for Gemini. Selections of the replaced models reset to the default.
- Grok uses `XAI_API_KEY`. The older `GROK_API_KEY` is still read; saving a Grok key in Settings stores it under the new name and removes the old item.

### Fixed
- The AppleScript `save audio` command writes the format named by the file extension. `.m4a`, `.wav`, `.aiff` and `.caf` are converted when the provider produces another format; `.mp3` from a provider that does not produce MP3, or an unknown extension, is reported as an error. Previously the provider's own format was written under any name.
- Real-time transcription receives audio again on macOS 27 when the selected input device is also the system default input; selecting that device explicitly left the input silent, with no error. Earlier macOS versions still select the device explicitly.
- Real-time transcription ends the recording when a change of audio devices stops the microphone (for example, when the default input switches), keeping the text so far or asking you to start again, instead of continuing as a silent recording.
- Trailing results from a stopped recording no longer overwrite a recording started right after it, and an error from a stopped recording no longer ends the new one.
- ElevenLabs text-to-speech sends the selected language as an ISO 639-1 code, so choosing a language takes effect with Flash v2.5 and Eleven v3.
- ElevenLabs real-time transcription no longer drops a phrase spoken again (such as "yes" twice); each committed segment is added once whether it is reported once or twice.
- OpenAI file transcription no longer offers AAC and AIFF files, which the OpenAI API rejects; the chooser, drop area and format list show only formats it accepts.
- Gemini file transcription accepts files up to 14 MB, so the Base64-encoded request stays within Gemini's 20 MB limit, and reads every text part of the response.
- The text-to-speech panel's ElevenLabs voice list updates when voices are fetched after it opens, and voices are fetched once a 1Password reference has been read, instead of showing a voice ID or the built-in list.

## [0.1.39] - 2026-09-27

### Added
- Idempotent AppleScript hide commands for speech panels and subtitles.
- Visible shortcut registration errors and duplicate shortcut guidance.
- Quick transcription displays recording errors beside the floating mic button.

### Changed
- Panel toggles change visibility without starting recording or speech; subtitle Stop keeps the overlay visible.
- Translation controls sit in a single labeled row below the editor, with the Translate button after the language and model settings and text sized to match the rest of the panel. Settings resize horizontally and show model descriptions separately.
- Speech-to-text and text-to-speech panels are opaque in the floating style as well.
- Improved keyboard focus, quick-microphone accessibility, reduced-motion behavior, drag-handle labels, and six-language guidance.
- Auxiliary tools open on the active Space, including full screen, instead of joining every Space; editable speech panels activate a normal desktop Space.
- OCR and window thumbnails use ScreenCaptureKit on macOS 14 and later.
- Permission setup can be skipped and remembers the choice. Missing permissions are explained when starting the relevant feature; text to speech works without microphone access.
- Gemini TTS now offers only Gemini 3.8 Flash TTS (default) and Flash-Lite TTS. Previous Gemini TTS model selections reset to the default.
- Unsupported or empty saved STT, TTS, and translation model selections reset to the current provider default.
- Gemini playback speed can be adjusted locally; exported audio keeps its original pace.

### Fixed
- Removed the TTS panel "Close" shortcut, which had no effect and was reported as a conflict with Stop Speaking (⌘.).
- The drop prompt no longer overlaps the empty-panel hint when an audio file is dragged over the STT panel, and the file transcription progress text is readable.
- File transcription preserves drafts, reports empty results, and accepts AIFF/AIF consistently.
- Initial speech-model downloads show cancellable progress before microphone capture begins.
- System-audio interruptions stop recognition and report an error.
- Dialogs attach to their parent windows, and restored windows remain reachable after display changes.
- Unverified automatic pastes are reported as copied to the clipboard.
- The Dock icon remains visible until all STT/TTS panels, Settings, and permission setup windows close.
- Dropping a text file inserts its contents at the drop position, supports Undo, and reports unsupported formats or invalid UTF-8 instead of inserting a path.
- Translation controls and subtitles use the same effective provider as translation execution, explain fallback, and hide cloud models when using macOS.
- Fixed floating STT, TTS, and subtitle windows not moving on macOS 27. Drag the handle at the top of each window; standard windows still move by their title bars.
- Improved audio capture reliability for devices with multiple streams and kept speech-recognition audio conversion in a serial pipeline.
- File transcription retries transient network and server errors, and cancels outstanding recognition when stopped.
- Corrected OCR coordinates on multiple displays and screen-recording permission checks.
- Preserved pending preference changes when quitting and prevented recording from starting after cancellation during preparation.
- Corrected cursor placement after inserting text containing emoji and preserved literal dollar signs in text replacement settings.
- Fixed TTS crashes when highlighting text containing emoji or combining characters.
- Stopping speech during generation prevents delayed playback and stale status updates.
- Saved audio respects changes to model, voice, speed, language, and text replacement settings.
- Quick transcription waits for trailing recognition results before pasting and returning text to AppleScript.
- Corrected FLAC, AAC, and AIFF identification when uploading audio for transcription.
- Prevented stale subtitle translations, WebSocket messages, and playback callbacks from changing a newer session.
- Temporary audio files remain available for the lifetime of playback.
- The AppleScript `show subtitle` command starts recording even if subtitle mode is already enabled.
- Updated the English and Japanese guides to match available models and settings.

### Security
- Gemini HTTP requests send API keys in authentication headers instead of request URLs.
- Updating a stored API key preserves the previous key if the Keychain update fails.
- The notarization script supports Keychain credential profiles.

## [0.1.38] - 2026-07-14

### Fixed
- **Gemini translation was broken and is now restored.** The default Gemini translation model `gemini-3.1-flash-lite-preview` was shut down by Google on 2026-05-25, so translating with the Gemini provider had been failing (404) since then. Switched to the GA model id `gemini-3.1-flash-lite`. `gemini-3.1-pro-preview` (the accuracy option) remains valid.

### Changed
- **Grok translation migrated ahead of model retirement.** `grok-4-1-fast-non-reasoning` / `grok-4-1-fast-reasoning` retire on 2026-08-15. Moved to the undated `grok-4.20-non-reasoning` (default) and `grok-4.20-reasoning` aliases — undated so they aren't affected when the underlying dated snapshots roll over. Saved selections of the old ids auto-migrate to the new default.
- **Grok TTS voices expanded from 5 to 26.** Added the 21 flagship voices xAI released on 2026-07-06 (Carina, Zagan, Helix, Orion, Luna, Iris, Altair, Zenith, Perseus, Helios, Lux, Kepler, Rigel, Cosmo, Celeste, Ursa, Sirius, Lumen, Castor, Naksh, Atlas), all multilingual. The original five (Eve, Ara, Rex, Sal, Leo) remain and stay the default.

## [0.1.37] - 2026-07-02

### Added
- **macOS native STT: language models now download automatically.** When you pick a language whose SpeechAnalyzer model isn't installed yet, SpeechDock requests the download via `AssetInventory` and shows "[Downloading language model...]" until it's ready, instead of failing opaquely and requiring a manual download. Locale support is validated upfront with a clear error for unsupported languages, and the analyzer is prewarmed (`prepareToAnalyze`) to shorten first-result latency.

### Changed
- **ElevenLabs STT segments finalize faster.** The session now pins `commit_strategy=vad` explicitly and shortens the VAD silence threshold from the API default 1.5 s to 0.8 s for microphone input (0.5 s for system-audio capture), bringing transcript finalization in line with the other providers.
- ElevenLabs STT: added handlers for the `input_error` and `unaccepted_terms` server events (surfaced as errors instead of being silently ignored); removed the `invalid_request` event name, which no longer exists in the API.

### Internal
- Build warnings reduced from 115 to 8: NSLock usage in async contexts migrated to `withLock {}` across the four WebSocket STT providers (Swift 6 readiness), `@preconcurrency` imports for Vision/AVFAudio, deprecated API replacements (`supportedRecognitionLanguages`, `activateIgnoringOtherApps`), and misc unused-variable fixes. The remaining 7 `CGWindowListCreateImage` deprecation warnings are deliberately retained while the app supports macOS 14 (the replacement rect-capture API requires macOS 15+); rationale documented in `ScreenCaptureService.swift`.
- Release workflow now downloads Sparkle 2.9.3 for `sign_update`, matching the framework version embedded in the app since v0.1.36.
- Verified against macOS 26.5.2 (25F84) and Xcode 26.6: clean build, no new warnings, all 198 tests pass. (26.5.2 is a security-only update with no API changes.)

## [0.1.36] - 2026-06-10

### Changed
- **Subtitle realtime translation responds much faster.** Per-provider debounce intervals shortened to match v0.1.34's faster default LLMs (Gemini 3.1 Flash Lite, GPT-5.4 Mini, Grok 4.1 Fast non-reasoning): macOS 300 → 200 ms, Gemini 600 → 350 ms, OpenAI 800 → 400 ms, Grok 800 → 350 ms. Combined with the new in-flight queue (below), end-to-end "speech → translated subtitle" delay now tracks API latency rather than debounce.
- **Subtitle translation pipeline now queues updates instead of dropping them.** Previously, while a translation request was in flight, every new partial-text update was discarded for the entire 1–2 s the API call took; only the next update after completion triggered a fresh translation. The pipeline now records the latest pending text and immediately fires another translation as soon as the current one completes, so long utterances with continuous OpenAI STT deltas track the spoken text smoothly instead of jumping in chunks.
- **Sparkle bumped from 2.8.1 to 2.9.3.** Picks up the two high-severity security fixes shipped in 2.9.2 (delta-update symlink-attack mitigation and appcast connection validation) and the 2.9.3 fix for initial-install failure on apps whose bundle ID ends in `.app` — directly affects `com.speechdock.app`.

### Fixed
- **ElevenLabs STT WebSocket parameters updated to match current API.** Replaced the `sample_rate` + `encoding` query params with `audio_format=pcm_16000`; the older params are no longer part of the documented API.
- **ElevenLabs STT now surfaces previously-silenced server errors.** Ten error event types (`auth_error`, `quota_exceeded`, `rate_limited`, `queue_overflow`, `resource_exhausted`, `session_time_limit_exceeded`, `chunk_size_exceeded`, `transcriber_error`, etc.) were falling into `default: break` with no user-visible feedback. They are now reported through the standard error delegate path. Two advisory events (`insufficient_audio_activity`, `commit_throttled`) are logged but no longer fatal.

## [0.1.35] - 2026-05-15

### Changed
- **OpenAI STT migrated to the GA Realtime API with streaming Whisper.**
  - New default model: `gpt-realtime-whisper` (replaces `gpt-4o-mini-transcribe-2025-12-15`). The Whisper realtime model emits a steady stream of `.delta` events as you speak, so the subtitle overlay now updates word-by-word during a continuous utterance instead of only when the server finalizes a segment. The other available models (`gpt-4o-mini-transcribe-2025-12-15`, `whisper-1`) only emit `.completed` after each commit — text appears in larger chunks rather than streaming, with higher per-segment accuracy as the trade-off.
  - Session setup switched from the deprecated `transcription_session.update` to GA `session.update` + `session.type: "transcription"` with the nested `audio.input` shape. `noise_reduction` is `near_field` for microphone capture and `far_field` for system-audio capture (videos, app audio).
  - Server VAD is no longer used. `gpt-realtime-whisper` rejects any `turn_detection` value, and the gpt-4o-mini-transcribe family's default server VAD auto-commits every ~200 ms (too aggressive). We now run client-side VAD against `audioLevelMonitor`'s noise-floor-adapted threshold and silence duration (with lower threshold / shorter silence for external sources), and send `input_audio_buffer.commit` ourselves when an utterance ends.
  - Force-commit safeguards: a single segment that runs longer than 60 s without a silence-triggered commit is committed anyway to bound buffer growth. If a `.completed` event fails to arrive within 10 s of a commit, the in-flight flag self-resets so subsequent utterances aren't silently dropped.
  - Existing users on the retired `gpt-4o-transcribe` snapshot are migrated to `gpt-realtime-whisper`. Saved selections of `gpt-4o-mini-transcribe-2025-12-15` or `whisper-1` are preserved.

### Fixed
- Pre-existing state bug: when `startRealtimeSTT` failed (network/API error during the initial `startListening`), `startRecording` still flipped `isRecording = true` and `transcriptionState = .recording`, leaving the menu bar showing "録音中" while the panel displayed the error and a Record button. The transition now short-circuits when `transcriptionState` is `.error`.

## [0.1.34] - 2026-04-28

### Changed
- **Translation models refreshed across all LLM providers**:
  - OpenAI: default `gpt-5-nano` → `gpt-5.4-mini`. Selectable list trimmed to `gpt-5.4-mini` (default) and `gpt-5.4-nano`. Older `gpt-5-*` and `gpt-5.2` IDs are no longer offered; saved selections fall through to the new default.
  - Gemini: default `gemini-3-flash-preview` → `gemini-3.1-flash-lite-preview` (cost roughly halved, low-latency tier optimized for streaming). `gemini-3.1-pro-preview` is the accuracy alternative.
  - Grok: default `grok-3-fast` → `grok-4-1-fast-non-reasoning` (cheaper, lower hallucination, no chain-of-thought overhead). `grok-4-1-fast-reasoning` is the alternative.
- **OpenAI STT**: default migrated from `gpt-4o-transcribe` (retired by OpenAI on 2026-02-28) to `gpt-4o-mini-transcribe-2025-12-15` — the current low-hallucination snapshot. Existing users on the retired ID are auto-migrated.
- **OpenAI TTS**: deprecated models removed from the picker (`gpt-4o-mini-tts` undated, `tts-1`, `tts-1-hd`). Only the dated snapshot `gpt-4o-mini-tts-2025-12-15` remains. Saved selections on removed IDs are auto-migrated to the new default.
- **Gemini STT**: replaced `gemini-2.0-flash-live-001` (deprecated 2026-02-18, scheduled shutdown 2026-06-01) with `gemini-3.1-flash-live-preview` as the secondary option. Existing users on the retired ID are auto-migrated.
- **ElevenLabs TTS**: trimmed picker to current generations only — `eleven_v3` (default) and `eleven_flash_v2_5` (low-latency). Older `eleven_multilingual_v2` / `eleven_turbo_v2_5` / `eleven_monolingual_v1` are auto-migrated to `eleven_v3`.
- File-transcription `STTModel` enum: `gpt-4o-transcribe` case removed (matching the realtime-side migration).

### Fixed
- **Gemini translation with thinking-capable models**: `gemini-3.1-pro-preview` always returns chain-of-thought parts (`"thought": true`) before the answer; the old parser grabbed the reasoning trace via `parts.first?["text"]` and translation appeared to silently fail. The parser now skips thought parts and concatenates remaining text. `thinkingConfig.thinkingLevel: "low"` is also requested to suppress thinking on Flash models where supported.
- **Gemini STT audio frame format**: switched `realtimeInput` audio payload from the deprecated `mediaChunks` array to `realtimeInput.audio`. The old form was rejected by `gemini-3.1-flash-live-preview` with a 1007 close (`realtime_input.media_chunks is deprecated. Use audio, video, or text instead.`); the new form works for both 2.5 Native Audio and 3.1 Flash Live.

## [0.1.33] - 2026-04-27

### Changed
- **Grok STT migrated to xAI's dedicated streaming API** (`wss://api.x.ai/v1/stt`).
  - Previously used the Voice Agent endpoint (`/v1/realtime`), which forced an AI audio reply for every utterance and blocked subsequent input — long sessions lost most of what was said. The new endpoint is transcription-only, so the issue is gone.
  - Audio is now sent as raw binary WebSocket frames; configuration is via URL query params (`sample_rate`, `encoding`, `interim_results`, `endpointing`, `language`).
  - Endpointing duration is computed adaptively from the live noise floor (range 300–800 ms for microphone, 250 ms for external audio).
  - The model ID `grok-2-public` is migrated automatically to `grok-stt` on next launch.
  - Display name changed from "Grok 2" / "Grok Realtime" to "Grok STT".
- **Grok TTS legacy Voice Agent code removed** (~340 lines). The dedicated `/v1/tts` REST API has been the active path since v0.1.31; the unused WebSocket path, system-prompt scaffolding, and PCM→M4A conversion have been deleted.

### Fixed
- Grok STT: send `language=xx` hint for supported languages (improves accuracy), but auto-detect for codes verified to silently stall on the xAI server (currently `ja`).
- Grok STT: wait up to 1.5 s for `transcript.done` after `audio.done` before closing the WebSocket, so the server-authoritative final transcript is captured instead of being cut off.
- Grok STT: dedupe finalized partials by `(start, text)` so xAI's two-event-per-utterance pattern (is_final, then speech_final with same text) no longer doubles the text. Robust to xAI dropping either flag in future revisions.
- `FileTranscriptionServiceTests.testFileTranscriptionError_FileNotFound` no longer fails on non-English locales (the assertion was comparing localized output to a hard-coded English string).

### Internal
- `dprint` now also forwards to `os_log` (subsystem `com.speechdock.app.dev`, category `debug`) in DEBUG builds, so `log stream --predicate 'subsystem == "com.speechdock.app.dev"' --level debug` surfaces app diagnostics without launching the binary from a terminal. Release builds are unaffected.

## [0.1.32] - 2026-04-21

### Fixed
- Subtitle overlay translation menu was inaccessible when STT language matched the translation target. The globe icon became disabled and the provider/language selectors were hidden at the same time, leaving no way to change the target language. Provider/language selectors are now shown in that state so users can pick a different target and re-enable translation.

### Changed
- Subtitle mode toggle unified into a single segmented control (Panel / Subtitle) in the STT panel header, replacing the duplicate subtitle indicator and footer toggle button.
- Subtitle overlay header UI: increased font sizes for the recording indicator, Stop button, font size / max lines controls, and provider/language selectors for better readability without changing subtitle text defaults.
- Subtitle overlay: maximum lines setting range extended from 2–6 to 2–8.

### Added
- "Panel" localization across en/ja/de/fr/ko/zh-Hans.

## [0.1.31] - 2026-04-18

### Added
- Gemini 3.1 Flash TTS as the Gemini TTS model (replaces 2.5 Flash/Pro TTS in the picker)
  - Dedicated TTS model with expressive inline voice tags (`[whispers]`, `[excited]`, etc.) and improved naturalness
  - REST-only — bypasses the Live API streaming path since this model does not support WebSocket streaming
  - Existing users on deprecated 2.5 Flash/Pro TTS settings are migrated automatically to 3.1 on next launch
- Grok TTS via xAI's dedicated TTS REST API (replaces the Voice Agent Realtime workaround in the picker)
  - 5 voices (eve, ara, rex, sal, leo) with 20+ languages and auto-detection
  - Supports inline expressive tags (`[pause]`, `[laugh]`, `[sigh]`, `[gulp]`) and wrapping tags (`<whisper>`, `<soft>`, `<loud>`, `<slow>`, `<fast>`)
  - Legacy Voice Agent WebSocket path is retained in the code for potential future use but no longer selectable
  - Existing users on `grok-2-public` are migrated automatically to `grok-tts` on next launch
- Inline voice-tag hints in the empty TTS panel placeholder for Gemini, Grok, and ElevenLabs v3
- Speed slider now disabled (with guidance text) for models without an API speed parameter: Gemini 3.1 Flash TTS, Grok TTS, and OpenAI gpt-4o-mini-tts
- Debug/Release build separation for simultaneous development and production use
  - Debug build uses `com.speechdock.app.dev` bundle ID and "SpeechDock Dev" display name
  - Green dot badge on menu bar icon for Debug builds (appearance-aware)
- Rake tasks for Dev workflow (`dev:run`, `dev:quit`, `dev:restart`)
- Homebrew Cask distribution via `yohasebe/homebrew-speechdock` tap
- Stop button on subtitle overlay for convenience
- Unified settings window with NavigationSplitView sidebar (9 categories)
- Multilingual localization: Simplified Chinese (zh-Hans), Korean (ko), German (de), French (fr)
- macOS 26+ Liquid Glass support for menu bar panel
- `Cmd + ,` keyboard shortcut support in menu bar panel
- Reactive permission setup window with real-time status monitoring (replaces quit-and-reopen flow)
  - PermissionService with polling + DistributedNotificationCenter for instant detection
  - Checklist UI showing Microphone (Required), Accessibility (Recommended), Screen Recording (Optional)
  - Permissions update in real-time without app restart
- Screen Recording permission warning in menu bar panel
- Permission-aware UI: buttons and input sources are disabled when required permissions are missing
  - Subtitle Mode and Floating Mic Button disabled without Microphone permission
  - OCR button disabled without Screen Recording permission
  - System Audio / App Audio input sources disabled without Screen Recording permission
  - Automatic fallback to microphone input when Screen Recording permission is revoked

### Changed
- Menu bar panel simplified to quick actions only (settings controls moved to Settings window)
- Settings window restructured from 4 tabs to 9 sidebar categories
- About window integrated into Settings as a category
- Permission checking delegated to PermissionService singleton (replaces inline checks in AppState)
- Subtitle Mode and Floating Mic Button toggles keep menu bar panel open (instead of closing it)
- Menu bar and settings sidebar icons use accent color

### Removed
- Audio input/output selectors from menu bar panel
- STT/TTS provider/model selectors from menu bar panel
- Old permission alert with "Open Settings & Quit" flow (replaced by reactive setup window)

## [0.1.26] - 2026-02-14

### Added
- Real-time subtitle translation with context-aware translation service
  - Per-provider debounce intervals (macOS: 300ms, Gemini: 600ms, OpenAI/Grok: 800ms)
  - LRU translation cache (200 entries) with pause detection (1.5s)
  - Inline translation toggle and language/provider selectors on subtitle overlay
  - Automatic sync of STT panel translation settings to subtitle mode
- macOS on-device translation provider (macOS 26+, no API key required)
- Grok (xAI) as translation provider
- Translation model selection per provider in Settings
- macOS native file transcription via SpeechAnalyzer (macOS 26+, offline)
- Japanese localization
- macOS 26 Liquid Glass UI support for floating panels

### Changed
- Translation controls redesigned: separate language selection from translation execution
- Subtitle translation uses provider's default model to avoid cross-provider conflicts
- Improved permission flow and debounced preferences saving
- Removed FluidAudio dependency and unused VADService (server-side VAD unaffected)
- Updated xcodeVersion to 26.0 for Xcode 26 / Swift 6.3 compatibility

### Fixed
- Preserve paragraph breaks when pasting selected text from rich-text sources
  - Browsers (Chrome, Safari, Firefox, Edge, Arc, Brave, Vivaldi, Opera, etc.) and rich-text editors (TextEdit, Mail, Notes, Pages, Word, Outlook, etc.) now use the clipboard HTML/RTF path instead of Accessibility API, which collapsed blank lines between paragraphs
  - Auto-paste logic picks the representation (plain text / HTML / RTF) that best preserves paragraph structure
  - HTML parser preprocessing injects `<br><br>` after block-level closing tags so NSAttributedString's parser emits proper `\n\n` paragraph boundaries
- Force unwraps replaced with safe guard-let patterns across translation services
- Accessibility API force casts now protected with CFGetTypeID checks
- `precondition` in LLMTranslation replaced with debug-only `assert`
- WindowService CFDictionary cast made safe with conditional cast
- Memory leaks and resource cleanup issues
- File transcription robustness and quit behavior improvements

## [0.1.25] - 2026-01-26

### Added
- Jekyll documentation site for project website
- Japanese documentation (README_ja.md, docs)

### Changed
- Improved release workflow with better error handling and auto-install
- Prepared repository for public release

### Fixed
- AppleScript thread safety issues causing app freeze
- AppleScript initialization wait pattern for reliable command execution

## [0.1.24] - 2026-01-25

### Added
- Floating Mic Button for quick transcription without opening STT panel
  - 48px draggable button with position persistence
  - Real-time text display HUD (320x120px)
  - Clipboard-based text insertion to frontmost app
  - Hotkey support (Ctrl+Option+M)
- AppleScript support with 16 commands and read/write properties
  - speak, stop/pause/resume speaking, save audio
  - show/toggle STT/TTS panels, subtitle mode
  - start/stop/toggle quick transcription
  - copy to clipboard, paste text, transcribe file, translate
- Keyboard Shortcuts HUD overlay (Ctrl+Option+/)

### Changed
- Improved AppleScript implementation quality and error handling
- Floating Mic Button uses NonActivatingWindow to prevent focus stealing
- Frontmost app tracking via NSWorkspace notification for reliable text insertion

### Fixed
- Floating mic button not stealing focus from target applications
- AppleScript shortcuts command naming consistency

## [0.1.21] - 2026-01-22

### Added
- RTL (right-to-left) language support for text display
- Translation model selection in Settings (per-provider model choice)

### Fixed
- Grok TTS now prevents agent-like responses (strict verbatim TTS instruction)

## [0.1.19] - 2026-01-22

### Added
- Grok (xAI) as translation provider
- Additional unit tests for TTS, audio conversion, and file transcription

### Changed
- Text selection now uses CGEvent instead of AppleScript (no System Events permission needed)
- Improved TTS text capture from other apps via hotkey

### Fixed
- TTS hotkey text capture when panel is already open
- Translation state properly resets when switching between STT/TTS panels
- Translated text background opacity refined for readability
- Translation revert now restores correct original text
- Text area becomes read-only when showing translated text
- Translation state resets when new text arrives in TTS panel

## [0.1.9] - 2026-01-22

### Added
- Translation feature for STT and TTS panels
  - OpenAI (GPT-5 Nano/Mini/5.2) and Gemini (3 Flash/Pro) providers
  - Inline translation controls with language selector
  - Original/translated text toggle
  - TTS language auto-sync on translation
- Audio file transcription via drag-and-drop or file picker
  - OpenAI Whisper (25MB), Gemini (20MB), ElevenLabs Scribe (25MB)
  - Provider-specific format and size validation
- Grok Realtime API for STT
- ElevenLabs Scribe v2 real-time STT

### Changed
- Renamed app from TypeTalk to SpeechDock
- Removed WhisperKit/Local Whisper provider (replaced by cloud providers)
- Improved STT/TTS panel UI layout and compact button styling

### Fixed
- OpenAI STT Japanese text encoding (Unicode normalization and sanitization)
- Grok STT transcription duplication (response item filtering)
- Gemini STT microphone input (48kHz to 16kHz audio resampling)
- Cmd+Q now closes panels instead of quitting the app
- Translation framework compilation for older SDK builds

## [0.1.8] - 2026-01-16

### Added
- Subtitle mode for real-time transcription overlay during recording
  - Customizable font size, opacity, position (top/bottom), and max lines
  - Draggable subtitle position with position memory
  - Toggle Subtitle Mode hotkey (`Ctrl + Option + S`)
  - Auto-hide STT panel option when subtitle mode is active
- SpeechAnalyzer support for macOS 26+ (no time limit, improved performance)
- Gemini Live API real-time streaming transcription
- OpenAI Realtime API streaming transcription

### Changed
- Menu bar panel now closes automatically when opening STT/TTS panels or Settings
- Replaced NSPopover with NSPanel for menu bar (more reliable, immediate display)

### Fixed
- Quit SpeechDock now works with single click (was requiring double-click when panels open)
- Subtitle panel dragging is now smooth (was jerky due to frequent state updates)
- Position setting (top/bottom) now works correctly when custom position was set
- Menu bar icon sometimes not responding to clicks (rewrote using NSPanel)

### Internal
- Modernized ClipboardService to use async/await instead of blocking Thread.sleep
- Modernized StatusBarManager image tinting to use NSImage drawing handler instead of deprecated lockFocus/unlockFocus

## [0.1.4] - 2026-01-14

### Added
- Auto-update support via Sparkle framework (checks for updates on startup)
- "Check for Updates..." menu item in menu bar
- Configurable font size for STT/TTS panel text areas (Settings > Appearance)
- VAD auto-stop settings configurable in Settings UI (minimum recording time, silence duration)
- Transcription loading overlay for Local Whisper, OpenAI, and Gemini providers
- Local Whisper STT provider using WhisperKit for on-device transcription
- Hover effect for menu bar action buttons (Start Recording, Read Selected Text)

### Changed
- Close button moved to top-left in STT and TTS panels
- Audio level indicator now has fixed height to prevent layout shifts

### Fixed
- Japanese/Chinese/Korean spacing in Gemini transcription (spurious spaces removed)
- 5-second audio capture delay in Local Whisper, OpenAI, and Gemini (VAD initialization now non-blocking)
- Speed slider alignment in Settings panel (Slow/Fast labels)
- Redundant labels in Settings sliders

## [0.1.3] - 2026-01-13

### Added
- System audio capture support (capture audio from system or specific apps)
- Audio input source selector in STT panel header and menu bar
- Microphone device selection in menu bar and STT panel
- Paste destination validation with warning when target window is no longer available
- Test target with initial unit tests for KeychainService and APIKeyManager
- CONTRIBUTING.md with development guidelines

### Changed
- Removed `~/.speechdock.env` config file support for security reasons
- API keys should now be stored via Settings UI (stored securely in macOS Keychain)
- Environment variables still supported for development use
- App Audio option removed from Settings panel (available only in menu bar and STT panel)
- App Audio settings are now session-only (reset to Microphone on app restart)
- Cmd+Q now closes panel instead of quitting app when STT/TTS panels are visible

### Fixed
- ElevenLabsTTS voice cache expiration check
- Timeout protection for isTranscribing flag to prevent potential deadlock
- applicationShouldTerminate race condition using MainActor.assumeIsolated
- MacOSTTS timer management for immediate invalidation on deallocation
- showTTSWindow flag synchronization issue
- Panel close (by any method) now properly stops STT/TTS processing
- Unsafe force cast in TextSelectionService with proper CFGetTypeID check
- Thread.sleep replaced with non-blocking RunLoop-based waiting in AppDelegate
- Thread safety added to KeychainService with NSLock
- MacOSTTS Process execution made async to avoid blocking main thread

### Security
- Debug logging now wrapped in `#if DEBUG` to prevent information leakage in production
- Removed plaintext API key storage option
- Fixed URL force unwraps in all API clients with proper guard statements
- Added temporary file cleanup on app startup and termination
- Improved clipboard operations with thread-safe locking and race condition protection
- Added clipboard state preservation with external modification detection
- Added retry logic for clipboard paste operations

## [0.1.2] - 2026-01-12

### Fixed
- Permission alerts now properly appear for accessory apps (no dock icon)
- Added debug logging for API key loading and permission checks

## [0.1.1] - 2026-01-12

### Added
- Support for `~/.speechdock.env` config file for API keys (recommended for Finder launch)
- Automatic permission prompts for Microphone and Accessibility on first launch

### Fixed
- API keys from environment variables now work when app is launched from Finder
- TTS provider selector now correctly defaults to macOS when no API keys are available
- UI text now consistently uses English (removed Japanese text from tooltips)

## [0.1.0] - 2026-01-11

### Added
- Initial release of SpeechDock
- **Speech-to-Text (STT)** support with multiple providers:
  - macOS native (Speech Recognition)
  - OpenAI (Whisper, GPT-4o Transcribe)
  - Google Gemini (2.5 Flash)
  - ElevenLabs (Scribe v2, Scribe v1)
- **Text-to-Speech (TTS)** support with multiple providers:
  - macOS native (AVSpeechSynthesizer)
  - OpenAI (GPT-4o Mini TTS, TTS-1, TTS-1 HD)
  - Google Gemini (2.5 Flash TTS, 2.5 Flash Lite TTS)
  - ElevenLabs (Eleven v3, Flash v2.5, Multilingual v2, Turbo v2.5)
- Global keyboard shortcuts for STT and TTS
- Menu bar interface with quick access to all features
- Floating window for real-time transcription display
- Floating window for TTS with text editing and word highlighting
- API key management via macOS Keychain
- Language selection for STT and TTS (Auto-detect or manual selection)
- Speed control for TTS playback
- Voice and model selection per provider
- Launch at login option
- Duplicate instance prevention

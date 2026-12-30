import XCTest
import AVFoundation
@testable import SpeechDock

final class RegressionTests: XCTestCase {
    @MainActor
    func testHighlightRangesWithEmojiCombiningMarksAndWhitespace() {
        for text in ["👨‍👩‍👧‍👦 a", "😀 hello world", "e\u{301} cafe\n日本語", "  one\t two\n", ""] {
            let ranges = TTSAudioPlaybackController.calculateWordRanges(for: text)
            let words = ranges.map { (text as NSString).substring(with: $0) }
            XCTAssertEqual(words, text.split(whereSeparator: { $0.isWhitespace }).map(String.init))
        }
    }

    func testModelSelectionAcrossProviderLists() {
        for ids in [["default"], ["one", "two"], []] {
            let fallback = ids.first ?? ""
            for invalid in ["", "retired", "unknown"] {
                XCTAssertEqual(ModelSelection.resolve(invalid, availableIDs: ids, defaultID: fallback), fallback)
            }
            for id in ids { XCTAssertEqual(ModelSelection.resolve(id, availableIDs: ids, defaultID: fallback), id) }
        }
    }

    func testAudioSignaturesAndOriginalExtensionFallback() {
        let fixtures: [(Data, String, String)] = [
            (Data("fLaC".utf8), "flac", "audio/flac"),
            (Data([0xff, 0xf1, 0x50, 0x80]), "aac", "audio/aac"),
            (Data([0xff, 0xf9, 0x50, 0x80]), "aac", "audio/aac"),
            (Data("FORM0000AIFF".utf8), "aiff", "audio/aiff"),
            (Data("FORM0000AIFC".utf8), "aiff", "audio/aiff"),
            (Data([0xff, 0xfb, 0x90, 0]), "mp3", "audio/mpeg")
        ]
        for (data, ext, mime) in fixtures {
            let format = AudioFormatConverter.normalizeFormat(data, originalExtension: "m4a")
            XCTAssertEqual(format.fileExtension, ext)
            XCTAssertEqual(format.mimeType, mime)
        }
        for ext in ["flac", "aac", "aiff", "webm"] {
            let format = AudioFormatConverter.normalizeFormat(Data(), originalExtension: ext.uppercased())
            XCTAssertEqual(format.fileExtension, ext)
            XCTAssertEqual(AudioFormatConverter.mimeTypeForGemini(from: format), format.mimeType)
        }
    }

    @MainActor
    func testTheSelectionInAPanelIsSpoken() async throws {
        let state = AppState(startServices: false)
        let service = DelayedTTS()
        state.ttsServiceFactory = { _ in service }
        state.ttsAutoSpeak = false
        defer { state.leavePanels() }
        state.showSTTPanel(allowAutoStart: false)
        try await Task.sleep(for: .milliseconds(300))
        try XCTUnwrap(PanelTextViewHolder.shared.textView).replaceAllText(with: "First sentence. Second sentence.")
        func select(_ part: String) async throws {
            try await Task.sleep(for: .milliseconds(300))
            let editor = try XCTUnwrap(PanelTextViewHolder.shared.textView)
            let range = (editor.string as NSString).range(of: part)
            XCTAssertNotEqual(range.location, NSNotFound)
            editor.setSelectedRange(range)
            state.panelSelection = { editor.selectionInUse(mainWindow: editor.window) }
        }
        try await select("Second sentence.")
        state.speakSelection(from: .current)
        XCTAssertFalse(state.showFloatingWindow)
        XCTAssertTrue(state.showTTSWindow)
        XCTAssertEqual(state.ttsText, "Second sentence.")

        // In the speech panel only the selected part is spoken, and the text stays
        let started = expectation(description: "speech started")
        service.started = { started.fulfill() }
        try await select("Second")
        state.speakSelection(from: .current)
        await fulfillment(of: [started], timeout: 1)
        XCTAssertEqual(state.ttsText, "Second sentence.")
        state.stopTTS()
        service.complete()
    }

    @MainActor
    func testASelectionBehindAnotherWindowIsNotSpoken() async throws {
        let state = AppState(startServices: false)
        defer { state.leavePanels() }
        state.showSTTPanel(allowAutoStart: false)
        try await Task.sleep(for: .milliseconds(300))
        let editor = try XCTUnwrap(PanelTextViewHolder.shared.textView)
        editor.replaceAllText(with: "Text in the panel")
        editor.selectAll(nil)
        XCTAssertEqual(editor.selectionInUse(mainWindow: editor.window), "Text in the panel")
        let settings = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: .titled, backing: .buffered, defer: false)
        settings.isReleasedWhenClosed = false
        XCTAssertNil(editor.selectionInUse(mainWindow: settings))
        XCTAssertNil(editor.selectionInUse(mainWindow: nil))
    }

    @MainActor
    func testScreenTextArrivingDuringARecordingWaits() {
        let state = AppState(startServices: false)
        defer { state.leavePanels() }
        state.isRecording = true
        state.ocrCoordinator.onTextRecognized?("Read from the screen")
        XCTAssertTrue(state.isRecording)
        XCTAssertFalse(state.showTTSWindow)
        state.isRecording = false
        state.showTTSPanel()
        XCTAssertEqual(state.ttsText, "Read from the screen")
    }

    @MainActor
    func testHidingThePanelStopsARecordingThatIsGettingReady() {
        let state = AppState(startServices: false)
        let service = FinishingSTT()
        service.isListening = true
        state.showSTTPanel(allowAutoStart: false)
        state.realtimeSTTService = service
        state.transcriptionState = .preparing
        state.hideSTTPanel()
        XCTAssertFalse(service.isListening)
        XCTAssertNil(state.realtimeSTTService)
        XCTAssertFalse(state.showFloatingWindow)
    }

    @MainActor
    func testAServiceWhoseKeyWasRemovedGivesWayToMacOS() {
        let state = AppState(startServices: false)
        state.selectedRealtimeProvider = .openAI
        state.selectedTTSProvider = .openAI
        state.isRecording = true
        state.ttsState = .speaking
        state.leaveServicesWithoutKey()
        XCTAssertEqual(state.selectedRealtimeProvider, .openAI, "not while it records")
        XCTAssertEqual(state.selectedTTSProvider, .openAI, "not while it speaks")
        state.isRecording = false
        state.transcriptionState = .idle
        state.ttsState = .idle
        XCTAssertEqual(state.selectedRealtimeProvider, .macOS)
        XCTAssertEqual(state.selectedTTSProvider, .macOS)
    }

    @MainActor
    func testFetchingVoicesTellsWhetherItWorked() async {
        var stored: [[TTSVoice]] = []
        var answer: [TTSVoice]? = nil
        let fetches = VoiceFetchCoordinator(request: { _ in answer }, store: { stored.append($0) })
        let failed = await fetches.fetch(apiKey: "synthetic")
        XCTAssertFalse(failed)
        answer = []
        let fetched = await fetches.fetch(apiKey: "synthetic")
        XCTAssertTrue(fetched)
        XCTAssertEqual(stored.count, 1)
    }

    @MainActor
    func testTheSameKeyEnteredAgainIsFetchedAnew() async {
        var stored = 0
        var answers: [CheckedContinuation<[TTSVoice]?, Never>] = []
        let fetches = VoiceFetchCoordinator(request: { _ in await withCheckedContinuation { answers.append($0) } },
                                            store: { _ in stored += 1 })
        let first = Task { await fetches.fetch(apiKey: "synthetic") }
        while answers.count < 1 { await Task.yield() }
        fetches.invalidate()
        let second = Task { await fetches.fetch(apiKey: "synthetic") }
        while answers.count < 2 { await Task.yield() }
        answers.forEach { $0.resume(returning: []) }
        _ = await (first.value, second.value)
        XCTAssertEqual(stored, 1)
    }

    @MainActor
    func testVoicesOnTheirWayAreDroppedWhenTheKeyChanges() async {
        var stored = 0
        var answer: CheckedContinuation<[TTSVoice]?, Never>?
        let asked = expectation(description: "voices requested")
        let fetches = VoiceFetchCoordinator(request: { _ in await withCheckedContinuation { answer = $0; asked.fulfill() } },
                                            store: { _ in stored += 1 })
        let fetch = Task { await fetches.fetch(apiKey: "synthetic") }
        await fulfillment(of: [asked], timeout: 1)
        fetches.invalidate()
        answer?.resume(returning: [])
        _ = await fetch.value
        XCTAssertEqual(stored, 0)
    }

    @MainActor
    func testSpeakingAnotherTextLeavesThePanel() async {
        let state = AppState(startServices: false)
        let service = DelayedTTS()
        let started = expectation(description: "speech started")
        service.started = { started.fulfill() }
        state.ttsServiceFactory = { _ in service }
        state.ttsText = "Written"
        state.speechPanelText = "Written"
        state.speak("From a script")
        await fulfillment(of: [started], timeout: 1)
        XCTAssertEqual(state.ttsText, "Written")
        XCTAssertEqual(state.speechPanelText, "Written")
        state.stopTTS()
        service.complete()
    }

    @MainActor
    func testCancelledFinishingCancelsTheServicesOwnTask() async {
        var wasCancelled = false
        let inner = Task { do { try await Task.sleep(for: .seconds(30)) } catch { wasCancelled = true } }
        let outer = Task { await inner.finishForwardingCancellation() }
        await Task.yield()
        outer.cancel()
        await outer.value
        XCTAssertTrue(wasCancelled)
    }

    @MainActor
    func testFinishingGivesUpOnAServiceThatDoesNotFinish() async {
        let service = FinishingSTT()
        service.finishes = false
        let result = await STTFinalization.finish(service, initialText: "partial", limit: .milliseconds(50))
        XCTAssertEqual(result, "partial")
        XCTAssertFalse(service.isListening)
        XCTAssertNil(service.delegate)
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertTrue(service.wasCancelled)
    }

    @MainActor
    func testFinalizationWaitsForTrailingResultAndDetachesDelegate() async {
        let service = FinishingSTT()
        let result = await STTFinalization.finish(service, initialText: "partial")
        XCTAssertEqual(result, "final result")
        XCTAssertTrue(service.finished)
        XCTAssertNil(service.delegate)
    }

    @MainActor
    func testFinalizationPreservesLastPartialWhenNoFinalArrives() async {
        let service = FinishingSTT()
        service.finalText = nil
        let result = await STTFinalization.finish(service, initialText: " partial ")
        XCTAssertEqual(result, "partial")
    }

    @MainActor
    func testSynthesisGenerationRejectsLateResponse() async {
        let lifecycle = SynthesisLifecycle()
        let old = lifecycle.generation
        lifecycle.invalidate()
        XCTAssertThrowsError(try lifecycle.check(old))
        XCTAssertNoThrow(try lifecycle.check(lifecycle.generation))
    }

    @MainActor
    func testStoppedTTSRejectsLateDelegateAndResponse() async {
        let app = AppState(startServices: false)
        let service = DelayedTTS()
        let started = expectation(description: "request started")
        service.started = { started.fulfill() }
        app.ttsServiceFactory = { _ in service }
        app.ttsText = "hello world"
        app.speakCurrentText()
        await fulfillment(of: [started], timeout: 1)
        let oldDelegate = service.delegate
        app.stopTTS()
        service.complete()
        oldDelegate?.ttsDidStartSpeaking(service)
        oldDelegate?.tts(service, didFailWithError: TTSError.audioError("late error"))
        await Task.yield()
        XCTAssertEqual(app.ttsState, .idle)
        XCTAssertNil(service.delegate)
    }

    @MainActor
    func testSameTextWithSameSettingsIsPlayedFromTheKeptAudio() async {
        let app = AppState(startServices: false)
        app.showTTSWindow = true
        var made = 0, replayed: [Data] = []
        app.ttsServiceFactory = { _ in
            made += 1
            let service = DelayedTTS()
            service.started = { service.complete() }
            return service
        }
        app.speechReplayFactory = { kept in
            replayed.append(kept.audio)
            let service = DelayedTTS()
            service.started = { service.complete() }
            return service
        }
        func speak(_ text: String) async {
            app.speak(text)
            for _ in 0..<20 where app.ttsState != .speaking { await Task.yield() }
            await Task.yield()
        }

        await speak("hello world")
        XCTAssertEqual(app.ttsState, .speaking)
        await speak("hello world")
        XCTAssertEqual(made, 1)
        XCTAssertEqual(replayed, [Data([0, 0])])

        // Another text, voice or a closed panel does not use it
        await speak("hello world")
        XCTAssertEqual(replayed.count, 2)
        await speak("another text")
        XCTAssertEqual(made, 2)
        app.selectedTTSVoice = "other"
        await speak("another text")
        XCTAssertEqual(made, 3)
        await speak("another text")
        XCTAssertEqual(replayed.count, 3)
        // Another speed is made up for in playback
        app.selectedTTSSpeed = 1.5
        await speak("another text")
        XCTAssertEqual(replayed.count, 4)
        // A speed that playback cannot make up for is generated
        app.selectedTTSSpeed = 8
        await speak("another text")
        XCTAssertEqual(made, 4)
        XCTAssertEqual(replayed.count, 4)
        // Without the panel nothing is kept
        app.showTTSWindow = false
        await speak("another text")
        XCTAssertEqual(made, 5)
        await speak("another text")
        XCTAssertEqual(made, 6)
        XCTAssertEqual(replayed.count, 4)
        app.stopTTS()
    }

    @MainActor
    func testPlayStoppedBeforeItBeganDoesNotBegin() async {
        let app = AppState(startServices: false)
        app.showTTSWindow = true
        let first = DelayedTTS()
        first.started = { first.complete() }
        app.ttsServiceFactory = { _ in first }
        var began = 0
        app.speechReplayFactory = { _ in
            let service = DelayedTTS()
            service.started = { began += 1 }
            return service
        }
        app.speak("hello world")
        for _ in 0..<20 where app.ttsState != .speaking { await Task.yield() }
        await Task.yield()
        var replays = 0
        let makeReplay = app.speechReplayFactory
        app.speechReplayFactory = { replays += 1; return makeReplay($0) }
        app.speak("hello world")
        app.stopTTS()
        for _ in 0..<5 { await Task.yield() }
        XCTAssertEqual(replays, 1)
        XCTAssertEqual(began, 0)
        XCTAssertEqual(app.ttsState, .idle)
    }

    @MainActor
    func testPausedSpeechEndsWhenTheVoiceOrTheTextChanges() {
        let app = AppState(startServices: false)
        app.ttsState = .paused
        app.selectedTTSSpeed = 1.5
        XCTAssertEqual(app.ttsState, .paused)
        app.selectedTTSVoice = "other"
        XCTAssertEqual(app.ttsState, .idle)
        app.ttsState = .paused
        app.selectedTTSLanguage = "ja"
        XCTAssertEqual(app.ttsState, .idle)
    }

    @MainActor
    func testPanelTextIsNotSpokenOrSavedWhileItIsTranslated() async {
        let app = AppState(startServices: false)
        var made = 0
        app.ttsServiceFactory = { _ in made += 1; return DelayedTTS() }
        app.ttsText = "hello world"
        app.showTTSWindow = true
        app.translationState = .translating
        app.speakCurrentText()
        app.synthesizeAndSaveTTSAudio("hello world")
        XCTAssertEqual(made, 0)
        XCTAssertEqual(app.ttsState, .idle)
        XCTAssertFalse(app.isSavingAudio)
        app.translationState = .idle

        // Nor is a part of it selected in the panel, nor the selection of another app put in its place
        app.translationState = .translating
        app.ttsText = "hello world"
        app.panelSelection = { "hello" }
        app.speakSelection(from: .current)
        XCTAssertEqual(made, 0)
        XCTAssertEqual(app.ttsText, "hello world")
        XCTAssertFalse(AppCommand.speech(app).isEnabled)
        app.translationState = .idle

        // A file being prepared keeps its text
        app.isSavingAudio = true
        app.speakCurrentText()
        app.speakSelection(from: .current)
        XCTAssertEqual(made, 0)
        XCTAssertEqual(app.ttsText, "hello world")
        app.ttsState = .paused
        XCTAssertEqual(AppCommand.pause(app)?.isEnabled, false)
        app.ttsState = .idle
        app.translateText("hello world", to: .japanese)
        XCTAssertFalse(app.translationState.isTranslating)
        // Text read from the screen meanwhile waits as well
        app.ocrCoordinator.onTextRecognized?("from the screen")
        XCTAssertEqual(app.ttsText, "hello world")
        var kept = KeptTexts()
        kept.keep("from the screen")
        kept.keep("a selection", isDraft: false)
        XCTAssertEqual((0..<2).map { _ in kept.takeLast().text }, ["a selection", "from the screen"])
        app.isSavingAudio = false

        // A translation in the transcription panel does not hold speech back
        app.showTTSWindow = false
        app.translationState = .translating
        XCTAssertTrue(app.canSpeakPanelText)
        XCTAssertTrue(AppCommand.speech(app).isEnabled)
        app.translationState = .idle
    }

    @MainActor
    func testSavedAudioHasTheSpeedItsProviderGivesIt() {
        XCTAssertEqual(TTSProvider.openAI.savedAudioSpeed(for: 2.0), 1.0)
        XCTAssertEqual(TTSProvider.macOS.savedAudioSpeed(for: 2.0), 2.0)
        XCTAssertEqual(TTSProvider.macOS.savedAudioSpeed(for: 0.25), 50.0 / 175.0, accuracy: 0.001)
        XCTAssertEqual(TTSProvider.elevenLabs.savedAudioSpeed(for: 2.0), 1.0)
    }

    @MainActor
    func testKeptAudioIsNotSaidToBeGenerated() async {
        let app = AppState(startServices: false)
        let first = DelayedTTS()
        first.started = { first.complete() }
        app.ttsServiceFactory = { _ in first }
        app.speechReplayFactory = { _ in DelayedTTS() }
        app.showTTSWindow = true
        app.speak("hello world")
        XCTAssertEqual(app.ttsState, .loading)
        for _ in 0..<20 where app.ttsState != .speaking { await Task.yield() }
        await Task.yield()
        app.ttsState = .idle
        app.speak("hello world")
        XCTAssertEqual(app.ttsState, .speaking)
        app.stopTTS()
    }

    @MainActor
    func testCancelledAudioSaveLeavesTheNextOneInProgress() async {
        let app = AppState(startServices: false)
        let first = DelayedTTS(), second = DelayedTTS()
        let firstStarted = expectation(description: "first save started")
        let secondStarted = expectation(description: "second save started")
        let firstFinished = expectation(description: "first save cleaned up")
        first.started = { firstStarted.fulfill() }
        second.started = { secondStarted.fulfill() }
        first.onClearCache = { firstFinished.fulfill() }
        var services = [first, second]
        app.ttsServiceFactory = { _ in services.removeFirst() }

        app.synthesizeAndSaveTTSAudio("first text")
        await fulfillment(of: [firstStarted], timeout: 1)
        app.cancelSaveAudio()
        XCTAssertFalse(app.isSavingAudio)
        app.synthesizeAndSaveTTSAudio("second text")
        await fulfillment(of: [secondStarted], timeout: 1)

        first.complete()
        await fulfillment(of: [firstFinished], timeout: 1)
        XCTAssertTrue(app.isSavingAudio)

        let secondFinished = expectation(description: "second save cleaned up")
        second.onClearCache = { secondFinished.fulfill() }
        second.complete()
        await fulfillment(of: [secondFinished], timeout: 1)
        XCTAssertFalse(app.isSavingAudio)
    }

    @MainActor
    func testOldAudioPlayerCallbacksDoNotFinishCurrentController() async throws {
        let controller = TTSAudioPlaybackController()
        let old = try AVAudioPlayer(data: AudioConverter.createWAVFromPCM(Data(repeating: 0, count: 4800)))
        var completions = 0
        controller.onFinishSpeaking = { _ in completions += 1 }
        controller.onError = { _ in completions += 1 }
        controller.audioPlayerDidFinishPlaying(old, successfully: true)
        controller.audioPlayerDecodeErrorDidOccur(old, error: TTSError.audioError("stale"))
        await Task.yield()
        await Task.yield()
        XCTAssertEqual(completions, 0)
    }

    @MainActor
    func testSpeedInTheAudioIsNotAppliedAgainInPlayback() {
        XCTAssertNil(MacOSTTS.wordsPerMinute(for: 1.0))
        XCTAssertEqual(MacOSTTS.wordsPerMinute(for: 1.5), 262)
        XCTAssertEqual(MacOSTTS.wordsPerMinute(for: 4.0), 500)
        XCTAssertEqual(MacOSTTS.playbackRate(for: 1.5, audioSpeed: 1.5), 1.0, accuracy: 0.001)
        XCTAssertEqual(MacOSTTS.playbackRate(for: 1.5, audioSpeed: 1.0), 1.5, accuracy: 0.001)
    }

    func testAudioCacheIncludesEverySynthesisInput() {
        func key(provider: TTSProvider = .gemini, model: String = "flash", voice: String = "zephyr",
                 speed: Double = 1, language: String = "", rules: [TextReplacementRule] = [],
                 settings: [BuiltInPattern: BuiltInPatternSetting] = [:]) -> TTSAudioCacheKey {
            TTSAudioCacheKey(text: "hello world", provider: provider, model: model, voice: voice,
                            speed: speed, language: language, rules: rules, builtInSettings: settings)
        }
        let baseline = key()
        for changed in [key(provider: .openAI), key(model: "lite"), key(voice: "kore"),
                        key(speed: 1.5), key(language: "ja"),
                        key(rules: [TextReplacementRule(find: "world", replace: "earth")]),
                        key(settings: [.url: BuiltInPatternSetting(isEnabled: true, replacement: "link")])] {
            XCTAssertNotEqual(baseline, changed)
        }
        XCTAssertEqual(baseline, key())
    }

    @MainActor
    func testSubtitleLanguageChangeRejectsInFlightResult() async {
        let app = AppState(startServices: false)
        app.selectedSTTLanguage = "en"
        app.translationProvider = .openAI
        app.translationTargetLanguage = .japanese
        app.subtitleTranslationEnabled = true
        let translator = DelayedTranslator()
        let service = SubtitleTranslationService(makeTranslator: { _, _ in translator })
        let started = expectation(description: "translation started")
        translator.started = { started.fulfill() }
        let task = Task { await service.processTextUpdate("hello", isFinal: true, appState: app) }
        await fulfillment(of: [started], timeout: 1)
        app.translationTargetLanguage = .french
        translator.complete("古い結果")
        await task.value
        XCTAssertEqual(app.subtitleTranslatedText, "")
        XCTAssertEqual(app.subtitleTranslationState, .idle)
    }

    @MainActor
    func testSubtitleResetRejectsInFlightError() async {
        let app = AppState(startServices: false)
        app.selectedSTTLanguage = "en"
        app.translationProvider = .openAI
        app.subtitleTranslationEnabled = true
        let translator = DelayedTranslator()
        let service = SubtitleTranslationService(makeTranslator: { _, _ in translator })
        let started = expectation(description: "translation started")
        translator.started = { started.fulfill() }
        let task = Task { await service.processTextUpdate("hello", isFinal: true, appState: app) }
        await fulfillment(of: [started], timeout: 1)
        service.invalidate(appState: app)
        translator.fail()
        await task.value
        XCTAssertEqual(app.subtitleTranslationState, .idle)
    }

    @MainActor
    func testSubtitleResetDoesNotLeaveLaterLinesWaiting() async {
        let app = AppState(startServices: false)
        app.selectedSTTLanguage = "en"
        app.translationProvider = .openAI
        app.translationTargetLanguage = .japanese
        app.subtitleTranslationEnabled = true
        let translator = DelayedTranslator()
        let service = SubtitleTranslationService(makeTranslator: { _, _ in translator })

        let firstStarted = expectation(description: "first translation started")
        translator.started = { firstStarted.fulfill() }
        let first = Task { await service.processTextUpdate("hello", isFinal: true, appState: app) }
        await fulfillment(of: [firstStarted], timeout: 1)
        service.reset()  // e.g. a new recording starts; the old result is now out of date
        translator.complete("古い結果")
        await first.value
        XCTAssertEqual(app.subtitleTranslationState, .idle)
        XCTAssertEqual(app.subtitleTranslatedText, "")

        let secondStarted = expectation(description: "next line is translated")
        translator.started = { secondStarted.fulfill() }
        let second = Task { await service.processTextUpdate("world", isFinal: true, appState: app) }
        await fulfillment(of: [secondStarted], timeout: 1)
        translator.complete("世界")
        await second.value
        XCTAssertEqual(app.subtitleTranslatedText, "世界")
    }

    @MainActor
    func testResumeThatFailsAtOnceKeepsTheError() async {
        let app = AppState(startServices: false)
        let service = DelayedTTS()
        let started = expectation(description: "request started")
        service.started = { started.fulfill() }
        app.ttsServiceFactory = { _ in service }
        app.ttsText = "hello world"
        app.speakCurrentText()
        await fulfillment(of: [started], timeout: 1)
        service.complete()
        await Task.yield()

        service.isPaused = true
        app.ttsState = .paused
        service.onResume = { service.delegate?.tts(service, didFailWithError: TTSError.audioError("output changed")) }
        app.pauseResumeTTS()

        if case .error = app.ttsState {} else { XCTFail("expected the error to stay, got \(app.ttsState)") }
    }

    @MainActor
    func testLineQueuedDuringASuccessfulRequestIsTranslatedNext() async {
        let app = AppState(startServices: false)
        app.selectedSTTLanguage = "en"
        app.translationProvider = .openAI
        app.translationTargetLanguage = .japanese
        app.subtitleTranslationEnabled = true
        let translator = DelayedTranslator()
        let service = SubtitleTranslationService(makeTranslator: { _, _ in translator })

        let firstStarted = expectation(description: "first translation started")
        translator.started = { firstStarted.fulfill() }
        let first = Task { await service.processTextUpdate("hello", isFinal: true, appState: app) }
        await fulfillment(of: [firstStarted], timeout: 1)
        await service.processTextUpdate("hello world", isFinal: true, appState: app)  // queued

        let nextStarted = expectation(description: "queued line follows")
        translator.started = { nextStarted.fulfill() }
        translator.complete("こんにちは")
        await first.value
        await fulfillment(of: [nextStarted], timeout: 1)
        translator.complete("こんにちは世界")
        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(app.subtitleTranslatedText, "こんにちは世界")
    }

    @MainActor
    func testResetDropsALineQueuedBeforeIt() async {
        let app = AppState(startServices: false)
        app.selectedSTTLanguage = "en"
        app.translationProvider = .openAI
        app.translationTargetLanguage = .japanese
        app.subtitleTranslationEnabled = true
        let translator = DelayedTranslator()
        let service = SubtitleTranslationService(makeTranslator: { _, _ in translator })

        let firstStarted = expectation(description: "first translation started")
        translator.started = { firstStarted.fulfill() }
        let first = Task { await service.processTextUpdate("hello", isFinal: true, appState: app) }
        await fulfillment(of: [firstStarted], timeout: 1)
        await service.processTextUpdate("old line", isFinal: true, appState: app)  // queued
        service.reset()  // the queued line belongs to the session that ended

        var startedAgain = false
        translator.started = { startedAgain = true }
        translator.complete("古い結果")
        await first.value
        try? await Task.sleep(for: .milliseconds(200))
        XCTAssertFalse(startedAgain)
        XCTAssertEqual(app.subtitleTranslationState, .idle)
    }

    @MainActor
    func testLineQueuedBehindADiscardedRequestIsTranslated() async {
        let app = AppState(startServices: false)
        app.selectedSTTLanguage = "en"
        app.translationProvider = .openAI
        app.translationTargetLanguage = .japanese
        app.subtitleTranslationEnabled = true
        let translator = DelayedTranslator()
        let service = SubtitleTranslationService(makeTranslator: { _, _ in translator })

        let firstStarted = expectation(description: "first translation started")
        translator.started = { firstStarted.fulfill() }
        let first = Task { await service.processTextUpdate("hello", isFinal: true, appState: app) }
        await fulfillment(of: [firstStarted], timeout: 1)
        service.reset()

        // The last line of the new session arrives while the old request is still out.
        await service.processTextUpdate("world", isFinal: true, appState: app)
        let queuedStarted = expectation(description: "queued line is translated without another update")
        translator.started = { queuedStarted.fulfill() }
        translator.complete("古い結果")
        await first.value
        await fulfillment(of: [queuedStarted], timeout: 1)
        translator.complete("世界")
        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(app.subtitleTranslatedText, "世界")
    }
}

@MainActor
private final class FinishingSTT: RealtimeSTTService {
    weak var delegate: RealtimeSTTDelegate?
    var isListening = true
    var selectedModel = "test"
    var selectedLanguage = ""
    var audioInputDeviceUID = ""
    var audioSource: STTAudioSource = .microphone
    var vadMinimumRecordingTime: TimeInterval = 0
    var vadSilenceDuration: TimeInterval = 0
    var finished = false
    var finishes = true
    var wasCancelled = false
    var finalText: String? = "final result"
    func startListening() async throws {}
    func stopListening() { isListening = false }
    func finishListening() async {
        guard finishes else {
            do { try await Task.sleep(for: .seconds(30)) } catch { wasCancelled = true }
            return
        }
        stopListening()
        await Task.yield()
        if let finalText { delegate?.realtimeSTT(self, didReceiveFinalResult: finalText) }
        finished = true
    }
    func availableModels() -> [RealtimeSTTModelInfo] { [] }
    func processAudioBuffer(_ buffer: AVAudioPCMBuffer) {}
}

@MainActor
private final class DelayedTTS: TTSService {
    weak var delegate: TTSDelegate?
    var isSpeaking = false
    var isPaused = false
    var selectedVoice = ""
    var selectedModel = ""
    var selectedSpeed: Double = 1
    var selectedLanguage = ""
    var audioOutputDeviceUID = ""
    var lastAudioData: Data?
    var audioFileExtension = "wav"
    var supportsSpeedControl = true
    var useStreamingMode = false
    var started: (() -> Void)?
    var continuation: CheckedContinuation<Void, Never>?
    func speak(text: String) async throws {
        await withCheckedContinuation { continuation = $0; started?() }
        lastAudioData = Data([0, 0])
        delegate?.ttsDidStartSpeaking(self)
    }
    func complete() { continuation?.resume(); continuation = nil }
    func stop() {}
    func pause() {}
    var onResume: (() -> Void)?
    func resume() { onResume?() }
    func setPlaybackRate(_ rate: Float) {}
    var onClearCache: (() -> Void)?
    func clearAudioCache() { lastAudioData = nil; onClearCache?() }
    func availableVoices() -> [TTSVoice] { [] }
    func availableModels() -> [TTSModelInfo] { [] }
    func speedRange() -> ClosedRange<Double> { 0.5...2 }
}

@MainActor
private final class DelayedTranslator: ContextualTranslator {
    let provider: TranslationProvider = .openAI
    var started: (() -> Void)?
    var continuation: CheckedContinuation<String, Error>?
    func translate(text: String, context: [TranslatedSentence], to targetLanguage: LanguageCode) async throws -> String {
        try await withCheckedThrowingContinuation { continuation = $0; started?() }
    }
    func cancel() {} // Deliberately simulate a transport that ignores cancellation.
    func complete(_ text: String) { continuation?.resume(returning: text); continuation = nil }
    func fail() { continuation?.resume(throwing: CancellationError()); continuation = nil }
}

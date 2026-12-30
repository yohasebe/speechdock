import SwiftUI

struct APISettingsView: View {
    @State private var edited: STTProvider?
    /// How many reads from 1Password this page is waiting for.
    @State private var reads = 0
    private let manager = APIKeyManager.shared

    var body: some View {
        SettingsPage {
            Section {
                ForEach(STTProvider.allCases) { provider in
                    let origin = manager.keyOrigin(for: provider)
                    let status = manager.keyStatus(of: origin)
                    SettingsRow {
                        HStack(spacing: 11) {
                            Circle()
                                .fill(color(of: status))
                                .frame(width: 8, height: 8)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: provider.rawValue)
                                description(of: status, from: origin).font(.callout).foregroundStyle(.secondary)
                            }
                        }
                    } control: {
                        HStack(spacing: 10) {
                            if status == .pending, reads > 0 { ProgressView().controlSize(.small) }
                            if case .failed = status {
                                Button("Try Again") { Task { await reading { await manager.reloadReference(for: provider) } } }
                            }
                            Button(origin == nil ? "Add Key..." : "Edit...") { edited = provider }
                                .accessibilityLabel(String(format: NSLocalizedString("Edit %@ API Key", comment: "Accessibility: provider name"), provider.rawValue))
                        }
                    }
                }
            } footer: {
                SettingsNote(!TranslationFactory.isMacOSTranslationAvailable
                    ? "Transcription and speech work without a key by using macOS. A key adds translation and the provider's voices, models and languages, and the provider charges for their use."
                    : "Transcription, speech and translation work without a key by using macOS. A key adds the provider's voices, models and languages, and the provider charges for their use.")
            }
        }
        .sheet(item: $edited) { APIKeyEditor(provider: $0) }
        .task {
            // Opening this page reads every 1Password reference at once (one approval).
            await reading { await manager.prepareReferences() }
        }
    }

    private func reading(_ read: () async -> Void) async {
        reads += 1
        await read()
        reads -= 1
    }

    private func color(of status: APIKeyStatus) -> Color {
        switch status {
        case .ready: return Palette.ready
        case .failed: return Palette.recording
        case .notSet, .pending: return Color.primary.opacity(0.2)
        }
    }

    /// Where the key comes from. A reference is described by its state, never by its text.
    private func description(of status: APIKeyStatus, from origin: APIKeyManager.KeyOrigin?) -> Text {
        if case .failed(let failure) = status { return Text(verbatim: failure.localizedDescription) }
        if status == .pending, reads > 0 { return Text("Waiting for 1Password...") }
        guard let origin else { return Text("Not Set") }
        if origin.isReference { return Text("1Password") }
        if origin.source == .environment {
            return Text(String(format: NSLocalizedString("Environment variable %@", comment: "API key source: variable name"), origin.name))
        }
        return Text("Keychain")
    }
}

/// Checks a key with its provider when the user asks for it. A pasted 1Password reference is read
/// at once, which sends nothing to the provider: the wait for 1Password is where time goes.
@MainActor @Observable
final class APIKeyCheck {
    enum Phase {
        case idle, waitingFor1Password, checking
        /// The reference could be read; the key has not been sent to the provider.
        case read
        case done(ValidationResult)
    }

    private(set) var phase: Phase = .idle
    /// What the phase is about.
    @ObservationIgnored private var value = ""
    /// What 1Password gave for `value`.
    @ObservationIgnored private var readValue: String?
    @ObservationIgnored private var reading: Task<Result<String, SecretReferenceFailure>, Never>?
    @ObservationIgnored private var checking: Task<ValidationResult, Never>?
    private let read: (String) async -> Result<String, SecretReferenceFailure>
    private let validate: (String) async -> ValidationResult

    init(read: @escaping (String) async -> Result<String, SecretReferenceFailure>,
         validate: @escaping (String) async -> ValidationResult) {
        self.read = read
        self.validate = validate
    }

    /// What is stored for the text in the field: without spaces around it, or quotes around a reference.
    static func value(of text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return SecretReference.isReference(trimmed) ? SecretReference.normalized(trimmed) : trimmed
    }

    /// Whether the change put in more than typing does.
    static func isPaste(from old: String, to new: String) -> Bool {
        let start = new.commonPrefix(with: old).count
        let end = zip(old.dropFirst(start).reversed(), new.dropFirst(start).reversed()).prefix { $0 == $1 }.count
        return new.count - start - end >= 8
    }

    func textChanged(from old: String, to new: String, savedValue: String) {
        cancel()
        let value = Self.value(of: new)
        guard SecretReference.isReference(value), value != savedValue, Self.isPaste(from: old, to: new) else { return }
        self.value = value
        startReading()
    }

    /// Checks `value` with the provider, or gives the result at hand or on its way. A failed check is tried again.
    func result(for value: String) async -> ValidationResult {
        if value != self.value {
            cancel()
            self.value = value
        }
        if let current = await currentCheck() { return current }
        var key = value
        if SecretReference.isReference(value) {
            let isReadable = switch phase {
            case .waitingFor1Password, .read: reading != nil
            default: false
            }
            let task = (isReadable ? reading : nil) ?? startReading()
            guard case .success(let read) = await task.value else {
                if case .done(let result) = phase, self.value == value { return result }
                return .networkError("")
            }
            // The text may have changed, or the same check started, during the wait
            guard self.value == value, reading == task else { return .networkError("") }
            if let current = await currentCheck() { return current }
            key = read
        }
        phase = .checking
        let task = Task { () -> ValidationResult in
            let result = await validate(key)
            if !Task.isCancelled { phase = .done(result) }
            return result
        }
        checking = task
        return await task.value
    }

    func cancel() {
        reading?.cancel()
        checking?.cancel()
        reading = nil
        checking = nil
        value = ""
        readValue = nil
        phase = .idle
    }

    /// What was read from 1Password for `reference`, if it was.
    func valueRead(for reference: String) -> String? {
        reference == value ? readValue : nil
    }

    private func currentCheck() async -> ValidationResult? {
        guard let checking else { return nil }
        switch phase {
        case .checking, .done(.valid): return await checking.value
        default: return nil
        }
    }

    @discardableResult
    private func startReading() -> Task<Result<String, SecretReferenceFailure>, Never> {
        reading?.cancel()
        let reference = value
        guard SecretReference.isWellFormed(reference) else {
            phase = .done(.invalid(SecretReferenceFailure.malformed.localizedDescription))
            let task = Task { Result<String, SecretReferenceFailure>.failure(.malformed) }
            reading = task
            return task
        }
        phase = .waitingFor1Password
        let task = Task { () -> Result<String, SecretReferenceFailure> in
            let result = await read(reference)
            guard !Task.isCancelled else { return result }
            switch result {
            case .success(let read):
                readValue = read
                phase = .read
            case .failure(let failure): phase = .done(.invalid(failure.localizedDescription))
            }
            return result
        }
        reading = task
        return task
    }
}

/// Changes or removes one provider's key.
struct APIKeyEditor: View {
    let provider: STTProvider
    @Environment(\.dismiss) private var dismiss

    @State private var apiKey: String = ""
    /// What the keychain holds for this provider, to tell an edited field from the saved one.
    @State private var savedValue: String = ""
    @State private var showKey: Bool = false
    @State private var isSaving: Bool = false
    @State private var saveError: String?
    /// The environment variable that stands in front of a key saved here, if there is one.
    @State private var environmentName: String?
    @State private var check: APIKeyCheck

    private let apiKeyManager = APIKeyManager.shared

    init(provider: STTProvider, check: APIKeyCheck? = nil) {
        self.provider = provider
        _check = State(initialValue: check ?? APIKeyCheck(read: { await APIKeyManager.shared.readReference($0) },
                                                 validate: { await APIKeyValidator.validate(key: $0, for: provider) }))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(String(format: NSLocalizedString("%@ API Key", comment: "Sheet title: provider name"), provider.rawValue))
                .font(.headline)

            VStack(alignment: .leading, spacing: 8) {
                Group {
                    if showKey {
                        TextField("API Key", text: $apiKey)
                    } else {
                        SecureField("API Key", text: $apiKey)
                    }
                }
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                // The value being checked is saved when the check ends; edits meanwhile would be lost.
                .disabled(isSaving)
                .onSubmit { save() }
                .onChange(of: apiKey) { old, new in
                    saveError = nil
                    check.textChanged(from: old, to: new, savedValue: savedValue)
                }
                Toggle("Show key", isOn: $showKey)
                // Room for the tallest state, two lines beside a button, is kept, so the sheet
                // stays as it is while a key is checked.
                ZStack(alignment: .leading) {
                    row(" \n ", symbol: "checkmark.circle", color: .clear, button: "Check")
                        .hidden()
                        .accessibilityHidden(true)
                    status
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 6) {
                // While 1Password is waited for, what to do takes the place of the first note, so the sheet keeps its size.
                ZStack(alignment: .topLeading) {
                    Text("Enter the key, or a 1Password reference such as op://vault/item/field. It is stored in the keychain.")
                        .opacity(isWaitingFor1Password ? 0 : 1)
                        .accessibilityHidden(isWaitingFor1Password)
                    Text("Approve the request if 1Password asks. The first read can take a while.")
                        .opacity(isWaitingFor1Password ? 1 : 0)
                        .accessibilityHidden(!isWaitingFor1Password)
                }
                Text(String(format: NSLocalizedString("Check and Save send the key to %@ to verify it.", comment: "API key editor: provider name"), provider.rawValue))
                if let environmentName {
                    Text(String(format: NSLocalizedString("The environment variable %@ is set and is used instead of a key saved here.", comment: "API key editor: variable name"), environmentName))
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            HStack {
                if !savedValue.isEmpty {
                    Button("Remove Key", role: .destructive, action: removeAPIKey)
                        .disabled(isSaving)
                }
                Spacer()
                Button("Cancel", role: .cancel, action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
        }
        .tint(Palette.accent)
        .padding(20)
        .frame(width: 440)
        .onAppear { loadAPIKey() }
        .onDisappear { check.cancel() }
    }

    private var isWaitingFor1Password: Bool {
        if case .waitingFor1Password = check.phase { return true }
        return false
    }

    /// The result of the check, below the field.
    @ViewBuilder
    private var status: some View {
        if let saveError {
            message(saveError, symbol: "exclamationmark.triangle.fill", color: Palette.recording)
        } else {
            switch check.phase {
            case .idle:
                if canSave { checkButton("Check") }
            case .waitingFor1Password:
                progress("Waiting for 1Password...")
            case .read:
                row(NSLocalizedString("Read from 1Password. The key has not been checked yet.", comment: "API key check"),
                    symbol: "checkmark.circle", color: .secondary, button: "Check")
            case .checking:
                progress("Checking...")
            case .done(.valid):
                message(NSLocalizedString("The key works.", comment: "API key check"), symbol: "checkmark.circle.fill", color: Palette.ready)
            case .done(.invalid(let reason)):
                row(reason, symbol: "exclamationmark.triangle.fill", color: Palette.recording, button: "Check Again")
            case .done(.networkError):
                row(NSLocalizedString("The key could not be checked. You can still save it.", comment: "API key check"),
                    symbol: "questionmark.circle", color: .secondary, button: "Check Again")
            }
        }
    }

    private func checkButton(_ title: LocalizedStringKey) -> some View {
        Button(title) { Task { _ = await check.result(for: APIKeyCheck.value(of: apiKey)) } }
            .disabled(!canSave)
    }

    /// A result and the button to check again side by side, so the sheet keeps its height.
    private func row(_ text: String, symbol: String, color: Color, button: LocalizedStringKey) -> some View {
        HStack(alignment: .center, spacing: 8) {
            message(text, symbol: symbol, color: color)
            Spacer(minLength: 0)
            checkButton(button)
        }
    }

    private func progress(_ text: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            ProgressView().controlSize(.small)
            Text(text).foregroundStyle(.secondary)
        }
    }

    private func message(_ text: String, symbol: String, color: Color) -> some View {
        Label { Text(verbatim: text).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: symbol).foregroundStyle(color) }
    }

    /// Something new to save: not empty, not what is already saved, and not busy.
    private var canSave: Bool {
        let value = APIKeyCheck.value(of: apiKey)
        return !value.isEmpty && value != savedValue && !isSaving
    }

    private func save() {
        guard canSave else { return }
        isSaving = true
        saveError = nil
        let value = APIKeyCheck.value(of: apiKey)
        let change = apiKeyManager.beginKeyChange(for: provider)
        Task {
            defer { isSaving = false }
            // A key the provider could not be asked about is saved; a rejected one is not.
            if case .invalid = await check.result(for: value) { return }
            do {
                if try apiKeyManager.setAPIKey(value, for: provider, ifStillCurrent: change) {
                    if let read = check.valueRead(for: value) { apiKeyManager.adoptReference(value, value: read) }
                    keyChanged()
                    dismiss()
                }
            } catch {
                show(error)
            }
        }
    }

    /// Closes the sheet; a key still being checked is not saved.
    private func cancel() {
        if isSaving { _ = apiKeyManager.beginKeyChange(for: provider) }
        dismiss()
    }

    private func loadAPIKey() {
        // The stored text: the key, or a 1Password reference (never its value).
        savedValue = apiKeyManager.storedKeychainValue(for: provider) ?? ""
        apiKey = savedValue
        let origin = apiKeyManager.keyOrigin(for: provider)
        environmentName = origin?.source == .environment ? origin?.name : nil
    }

    private func removeAPIKey() {
        do {
            try apiKeyManager.deleteAPIKey(for: provider)
            keyChanged()
            AppState.shared.leaveServicesWithoutKey()
            dismiss()
        } catch {
            show(error)
        }
    }

    /// Voices fetched with the key before belong to its account.
    private func keyChanged() {
        if provider == .elevenLabs { ElevenLabsTTS.forgetVoices() }
    }

    private func show(_ error: Error) {
        saveError = String(format: NSLocalizedString("Error: %@", comment: "API key error"), error.localizedDescription)
    }
}

import SwiftUI

struct APISettingsView: View {
    @State private var edited: STTProvider?
    private let manager = APIKeyManager.shared

    var body: some View {
        SettingsPage {
            Section {
                ForEach(STTProvider.allCases) { provider in
                    SettingsRow {
                        HStack(spacing: 11) {
                            Circle()
                                .fill(statusColor(of: provider))
                                .frame(width: 8, height: 8)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: provider.rawValue)
                                status(of: provider).font(.callout).foregroundStyle(.secondary)
                            }
                        }
                    } control: {
                        HStack(spacing: 10) {
                            if case .failed = manager.keyStatus(for: provider) {
                                Button("Try Again") { Task { await manager.reloadReference(for: provider) } }
                            }
                            Button(manager.keyOrigin(for: provider) == nil ? "Add Key..." : "Edit...") { edited = provider }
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
            await manager.prepareReferences()
        }
    }

    private func statusColor(of provider: STTProvider) -> Color {
        if case .failed = manager.keyStatus(for: provider) { return Palette.recording }
        return manager.keyOrigin(for: provider) == nil ? Color.primary.opacity(0.2) : Palette.ready
    }

    /// Where the key comes from. A reference is described by its state, never by its text.
    private func status(of provider: STTProvider) -> Text {
        if case .failed(let failure) = manager.keyStatus(for: provider) {
            return Text(verbatim: failure.localizedDescription)
        }
        guard let origin = manager.keyOrigin(for: provider) else { return Text("Not Set") }
        if origin.isReference { return Text("1Password") }
        if origin.source == .environment {
            return Text(String(format: NSLocalizedString("Environment variable %@", comment: "API key source: variable name"), origin.name))
        }
        return Text("Keychain")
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
    @State private var isValidating: Bool = false
    @State private var saveMessage: String?

    private let apiKeyManager = APIKeyManager.shared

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
                .disabled(isValidating || isSaving)
                .onSubmit { save() }
                Toggle("Show key", isOn: $showKey)
            }

            Text("Enter the key, or a 1Password reference such as op://vault/item/field. It is stored in the keychain.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let saveMessage {
                Text(verbatim: saveMessage)
                    .foregroundStyle(Palette.recording)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                if apiKeyManager.apiKeySource(for: provider) == .keychain {
                    Button("Remove Key", role: .destructive, action: removeAPIKey)
                        .disabled(isValidating || isSaving)
                }
                Spacer()
                if isValidating {
                    ProgressView().controlSize(.small)
                    Text("Checking...").foregroundStyle(.secondary)
                }
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(isValidating || isSaving)
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
        }
        .tint(Palette.accent)
        .padding(20)
        .frame(width: 440)
        .onAppear { loadAPIKey() }
    }

    private func save() {
        guard canSave else { return }
        Task { await saveAPIKey() }
    }

    private func loadAPIKey() {
        // The stored text: the key, or a 1Password reference (never its value).
        savedValue = apiKeyManager.storedKeychainValue(for: provider) ?? ""
        apiKey = savedValue
    }

    /// Something new to save: not empty, not what is already saved, and not busy.
    private var canSave: Bool {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        // A reference is compared without the quotes it is saved without.
        let value = SecretReference.isReference(trimmed) ? SecretReference.normalized(trimmed) : trimmed
        return !value.isEmpty && value != savedValue && !isSaving && !isValidating
    }

    private func saveAPIKey() async {
        let change = apiKeyManager.beginKeyChange(for: provider)
        isValidating = true
        saveMessage = nil

        var trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let result: ValidationResult
        if SecretReference.isReference(trimmed) {
            trimmed = SecretReference.normalized(trimmed)
            result = await validateReference(trimmed)
        } else {
            result = await APIKeyValidator.validate(key: trimmed, for: provider)
        }
        isValidating = false

        switch result {
        case .valid:
            isSaving = true
            do {
                guard try apiKeyManager.setAPIKey(trimmed, for: provider, ifStillCurrent: change) else { isSaving = false; return }
                apiKey = trimmed
                savedValue = trimmed
                saveMessage = nil
                dismiss()
            } catch {
                saveMessage = String(format: NSLocalizedString("Error: %@", comment: "API key error"), error.localizedDescription)
            }
            isSaving = false

        case .invalid(let reason):
            saveMessage = reason

        case .networkError:
            isSaving = true
            do {
                guard try apiKeyManager.setAPIKey(trimmed, for: provider, ifStillCurrent: change) else { isSaving = false; return }
                apiKey = trimmed
                savedValue = trimmed
                saveMessage = NSLocalizedString("Could not verify (saved anyway)", comment: "API key saved without validation")
            } catch {
                saveMessage = String(format: NSLocalizedString("Error: %@", comment: "API key error"), error.localizedDescription)
            }
            isSaving = false
        }

    }

    /// Reads the reference with `op read` and validates the value it gives.
    /// Only the reference is saved; the value stays in memory.
    private func validateReference(_ reference: String) async -> ValidationResult {
        guard SecretReference.isWellFormed(reference) else {
            return .invalid(NSLocalizedString("Use the form op://vault/item/field", comment: "1Password reference format"))
        }
        switch await apiKeyManager.readReference(reference) {
        case .success(let value):
            return await APIKeyValidator.validate(key: value, for: provider)
        case .failure(let failure):
            return .invalid(failure.localizedDescription)
        }
    }

    private func removeAPIKey() {
        do {
            try apiKeyManager.deleteAPIKey(for: provider)
            apiKey = ""
            savedValue = ""
            dismiss()
        } catch {
            saveMessage = String(format: NSLocalizedString("Error: %@", comment: "API key error"), error.localizedDescription)
        }
    }
}

import AppKit

/// Questions and failures about the saved transcriptions.
@MainActor
enum HistoryAlert {
    static func confirmDeletion(count: Int, includesUnreadable: Bool = false) -> Bool {
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("Delete saved transcriptions?", comment: "Delete history alert title")
        var messages: [String] = []
        if includesUnreadable {
            messages.append(NSLocalizedString("An earlier history that could not be read is deleted too.", comment: "Delete history alert message"))
        }
        messages.append(String(format: NSLocalizedString("Saved transcriptions to be deleted: %d. This cannot be undone.", comment: "Delete history alert message"), count))
        alert.informativeText = messages.joined(separator: "\n")
        alert.addButton(withTitle: NSLocalizedString("Delete", comment: "Delete button")).hasDestructiveAction = true
        alert.addButton(withTitle: NSLocalizedString("Cancel", comment: "Cancel button"))
        return alert.runModal() == .alertFirstButtonReturn
    }

    static func reportingDeletionFailure(_ deletion: () throws -> Void) {
        reportingFailure(NSLocalizedString("Could Not Delete Transcriptions", comment: "Delete history failure title"), deletion)
    }

    /// Runs a change and says so when the file could not be written.
    static func reportingFailure(_ title: String, _ change: () throws -> Void) {
        do {
            try change()
        } catch {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = title
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: NSLocalizedString("OK", comment: "OK button"))
            WindowPresentation.alert(alert)
        }
    }
}

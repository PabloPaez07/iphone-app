import AppIntents

/// Permite empezar a grabar con el botón de acción del iPhone, con Siri o desde Atajos.
struct RecordReminderIntent: AppIntent {
    static let title: LocalizedStringResource = "Grabar un aviso"
    static let description = IntentDescription("Abre la app y empieza a grabar.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        ReminderStore.shared.isRecording = true
        return .result()
    }
}

struct AvisosShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RecordReminderIntent(),
            phrases: ["Graba un aviso en \(.applicationName)"],
            shortTitle: "Grabar aviso",
            systemImageName: "mic.fill"
        )
    }
}

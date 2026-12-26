import AppIntents

/// Permite empezar a grabar con el botón de acción del iPhone, con Siri o desde Atajos.
public struct RecordReminderIntent: AppIntent {
    public static let title: LocalizedStringResource = "Grabar un aviso"
    public static let description = IntentDescription("Abre la app y empieza a grabar.")
    public static let openAppWhenRun: Bool = true

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        ReminderStore.shared.isRecording = true
        return .result()
    }
}

public struct AvisosShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RecordReminderIntent(),
            phrases: ["Graba un aviso en \(.applicationName)"],
            shortTitle: "Grabar aviso",
            systemImageName: "mic.fill"
        )
    }
}

import Foundation
#if canImport(AlarmKit)
import ActivityKit
import AlarmKit
import AppIntents
import SwiftUI
#endif

/// Avisos mediante alarmas del sistema (AlarmKit), que suenan incluso en silencio.
/// No necesita ningún permiso de desarrollador: vale con una cuenta gratuita de Apple.
@MainActor
enum AlarmScheduler {
    enum Failure: Error { case notSupported }

    static var isSupported: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    static func isAuthorized(askIfNeeded: Bool) async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let manager = AlarmManager.shared
            switch manager.authorizationState {
            case .authorized:
                return true
            case .notDetermined:
                guard askIfNeeded else { return false }
                let answer = try? await manager.requestAuthorization()
                return answer == .authorized
            default:
                return false
            }
        }
        #endif
        return false
    }

    static func schedule(_ request: AlertRequest) async throws {
        #if canImport(AlarmKit)
        guard #available(iOS 26.0, *) else { throw Failure.notSupported }

        let attributes = AlarmAttributes<ReminderMetadata>(
            presentation: AlarmPresentation(alert: alert(for: request)),
            metadata: ReminderMetadata(),
            tintColor: Color(red: 0.91, green: 0.29, blue: 0.20)
        )
        var listen: (any LiveActivityIntent)?
        if let reminderID = request.reminderID {
            listen = ListenIntent(alarmID: request.id, reminderID: reminderID)
        }
        var sound = AlertConfiguration.AlertSound.default
        if let name = request.sound { sound = .named(name) }

        let configuration = AlarmManager.AlarmConfiguration<ReminderMetadata>.alarm(
            schedule: Alarm.Schedule.fixed(request.date),
            attributes: attributes,
            stopIntent: nil,
            secondaryIntent: listen,
            sound: sound
        )
        _ = try await AlarmManager.shared.schedule(id: request.id, configuration: configuration)
        #else
        throw Failure.notSupported
        #endif
    }

    static func cancel(_ id: UUID) {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            // Da error si no hay ninguna alarma con ese identificador, y entonces no hay nada que hacer.
            try? AlarmManager.shared.cancel(id: id)
        }
        #endif
    }

    static func scheduledIDs() -> Set<UUID> {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let alarms = (try? AlarmManager.shared.alarms) ?? []
            return Set(alarms.map(\.id))
        }
        #endif
        return []
    }

    #if canImport(AlarmKit)
    @available(iOS 26.0, *)
    private static func alert(for request: AlertRequest) -> AlarmPresentation.Alert {
        let title = LocalizedStringResource(stringLiteral: request.title)
        var listen: AlarmButton?
        var behavior: AlarmPresentation.Alert.SecondaryButtonBehavior?
        if request.reminderID != nil {
            listen = AlarmButton(text: "Escuchar", textColor: .white, systemImageName: "play.fill")
            behavior = .custom
        }
        // Desde iOS 26.1, el botón de parar lo pone el propio iPhone.
        if #available(iOS 26.1, *) {
            return AlarmPresentation.Alert(
                title: title,
                secondaryButton: listen,
                secondaryButtonBehavior: behavior
            )
        }
        return AlarmPresentation.Alert(
            title: title,
            stopButton: AlarmButton(text: "Parar", textColor: .white, systemImageName: "stop.fill"),
            secondaryButton: listen,
            secondaryButtonBehavior: behavior
        )
    }
    #endif
}

#if canImport(AlarmKit)
/// AlarmKit exige un tipo para guardar datos propios en la alarma. Aquí no hacen falta.
@available(iOS 26.0, *)
struct ReminderMetadata: AlarmMetadata {}

/// Botón «Escuchar» de la alarma: la para, abre la app y reproduce la grabación entera.
/// Tiene que ser público: si no, iOS puede no encontrarlo al tocar el botón.
@available(iOS 26.0, *)
public struct ListenIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Escuchar el aviso"
    public static let openAppWhenRun: Bool = true
    public static let isDiscoverable: Bool = false

    @Parameter(title: "Alarma") public var alarmID: String
    @Parameter(title: "Aviso") public var reminderID: String

    public init() {
        alarmID = ""
        reminderID = ""
    }

    init(alarmID: UUID, reminderID: UUID) {
        self.alarmID = alarmID.uuidString
        self.reminderID = reminderID.uuidString
    }

    @MainActor
<<<<<<< HEAD
    func perform() async throws -> some IntentResult {
        NSLog("PRUEBA intent: perform de Escuchar, alarma \(alarmID)")
=======
    public func perform() async throws -> some IntentResult {
>>>>>>> main
        if let id = UUID(uuidString: alarmID) {
            try? AlarmManager.shared.stop(id: id)
        }
        if let id = UUID(uuidString: reminderID) {
            ReminderStore.shared.listen(to: id)
        }
        return .result()
    }
}
#endif

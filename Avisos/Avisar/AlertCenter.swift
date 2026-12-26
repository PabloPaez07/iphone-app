import Foundation

/// Las dos maneras de avisar que ofrece iOS.
enum AlertStyle: String, CaseIterable, Identifiable {
    /// Suena aunque el iPhone esté en silencio o en un modo de concentración. Desde iOS 26.
    case alarm
    /// Respeta el modo silencio.
    case notification

    var id: String { rawValue }

    var title: String {
        switch self {
        case .alarm: return "Alarma"
        case .notification: return "Notificación"
        }
    }

    var explanation: String {
        switch self {
        case .alarm: return "Suena aunque el iPhone esté en silencio o en un modo de concentración, con el volumen del timbre."
        case .notification: return "No suena si el iPhone está en silencio."
        }
    }
}

/// Lo que hay que programar en el iPhone.
struct AlertRequest {
    let id: UUID
    let title: String
    let body: String
    let date: Date
    /// Archivo dentro de Library/Sounds. Sin él, suena el tono normal del iPhone.
    let sound: String?
    /// Aviso que se escucha al tocar «Escuchar».
    let reminderID: UUID?
}

/// Programa y cancela los avisos, eligiendo la mejor manera que permita el iPhone.
@MainActor
enum AlertCenter {
    enum Failure: Error { case noPermission }

    /// Devuelve la manera de avisar que tiene permiso, empezando por la preferida.
    static func authorizedStyle(preferred: AlertStyle, askIfNeeded: Bool) async -> AlertStyle? {
        if preferred == .alarm, await AlarmScheduler.isAuthorized(askIfNeeded: askIfNeeded) {
            return .alarm
        }
        if await NotificationScheduler.isAuthorized(askIfNeeded: askIfNeeded) {
            return .notification
        }
        return nil
    }

    /// Programa el aviso y devuelve la manera de avisar que se ha usado al final.
    @discardableResult
    static func schedule(
        _ request: AlertRequest,
        preferred: AlertStyle,
        askIfNeeded: Bool
    ) async throws -> AlertStyle {
        cancel(request.id)
        guard let style = await authorizedStyle(preferred: preferred, askIfNeeded: askIfNeeded) else {
            throw Failure.noPermission
        }
        guard style == .alarm else {
            try await NotificationScheduler.schedule(request)
            return .notification
        }
        do {
            try await AlarmScheduler.schedule(request)
            return .alarm
        } catch {
            // iOS limita cuántas alarmas puede tener una app. Mejor una notificación que nada.
            guard await NotificationScheduler.isAuthorized(askIfNeeded: askIfNeeded) else { throw error }
            try await NotificationScheduler.schedule(request)
            return .notification
        }
    }

    static func cancel(_ id: UUID) {
        AlarmScheduler.cancel(id)
        NotificationScheduler.cancel(id)
    }

    static func scheduledIDs() async -> Set<UUID> {
        await NotificationScheduler.scheduledIDs().union(AlarmScheduler.scheduledIDs())
    }
}

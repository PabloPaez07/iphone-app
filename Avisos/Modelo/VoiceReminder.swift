import Foundation

/// Un aviso: una grabación con tu voz y el momento en que tiene que sonar.
struct VoiceReminder: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var date: Date
    /// Grabación original, dentro de `Folders.recordings`.
    var recording: String
    /// Sonido que reproduce el iPhone a la hora elegida, dentro de `Folders.sounds`.
    var sound: String
    var duration: TimeInterval
    var createdAt: Date

    var displayTitle: String {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? "Aviso de voz" : clean
    }

    var recordingURL: URL { Folders.recordings.appendingPathComponent(recording) }
    var soundURL: URL { Folders.sounds.appendingPathComponent(sound) }
}

/// Carpetas privadas de la app.
enum Folders {
    static let recordings = folder(in: .applicationSupportDirectory, named: "Grabaciones")

    /// iOS solo busca los sonidos propios de las alarmas y las notificaciones en Library/Sounds.
    static let sounds = folder(in: .libraryDirectory, named: "Sounds")

    static let database = folder(in: .applicationSupportDirectory, named: "Datos")
        .appendingPathComponent("avisos.json")

    private static func folder(in base: FileManager.SearchPathDirectory, named name: String) -> URL {
        let manager = FileManager.default
        let root = manager.urls(for: base, in: .userDomainMask)[0]
        let url = root.appendingPathComponent(name, isDirectory: true)
        try? manager.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}

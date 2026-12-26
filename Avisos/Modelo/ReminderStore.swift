import Combine
import Foundation
import UIKit

/// Guarda los avisos y se encarga de que el iPhone los tenga siempre programados.
@MainActor
final class ReminderStore: ObservableObject {
    static let shared = ReminderStore()

    enum Failure: LocalizedError {
        case pastDate

        var errorDescription: String? { "Esa hora ya ha pasado. Elige otra." }
    }

    struct Day: Identifiable {
        let date: Date
        let reminders: [VoiceReminder]
        var id: Date { date }
    }

    @Published private(set) var reminders: [VoiceReminder] = []
    @Published private(set) var now = Date()
    /// Falso cuando no hay permiso para alarmas ni para notificaciones.
    @Published private(set) var canAlert = true
    /// Cómo avisa de verdad el iPhone, que puede no ser lo elegido si falta un permiso.
    @Published private(set) var activeStyle: AlertStyle?
    /// Muestra la pantalla de grabar.
    @Published var isRecording = false

    private var pendingListen: UUID?
    private var isRefreshing = false
    private static let expiryAlertID = UUID(uuidString: "5B0B6E0C-3C1D-4B57-9B7C-0A7F2E6D9A11")!

    private init() {
        guard let data = try? Data(contentsOf: Folders.database) else { return }
        reminders = (try? JSONDecoder().decode([VoiceReminder].self, from: data)) ?? []
    }

    // MARK: Listas

    var upcoming: [VoiceReminder] {
        reminders.filter { $0.date > now }.sorted { $0.date < $1.date }
    }

    var past: [VoiceReminder] {
        reminders.filter { $0.date <= now }.sorted { $0.date > $1.date }
    }

    var upcomingByDay: [Day] {
        Dictionary(grouping: upcoming) { Calendar.spanish.startOfDay(for: $0.date) }
            .map { Day(date: $0.key, reminders: $0.value) }
            .sorted { $0.date < $1.date }
    }

    // MARK: Cambios

    func create(from temporary: URL, duration: TimeInterval, title: String, date: Date) async throws {
        let date = date.atStartOfMinute
        guard date > Date() else { throw Failure.pastDate }

        let id = UUID()
        var reminder = VoiceReminder(
            id: id,
            title: title,
            date: date,
            recording: "\(id.uuidString).caf",
            sound: "",
            duration: duration,
            createdAt: Date()
        )
        try FileManager.default.copyItem(at: temporary, to: reminder.recordingURL)
        reminder.sound = try await makeSound(for: reminder)
        reminders.append(reminder)
        save()
        await schedule(reminder, askIfNeeded: true)
    }

    func update(_ reminder: VoiceReminder, title: String, date: Date) async throws {
        let date = date.atStartOfMinute
        guard date > Date() else { throw Failure.pastDate }
        let sound = try await makeSound(for: reminder)
        guard let index = reminders.firstIndex(where: { $0.id == reminder.id }) else { return }
        reminders[index].title = title
        reminders[index].date = date
        reminders[index].sound = sound
        save()
        await schedule(reminders[index], askIfNeeded: true)
        try? FileManager.default.removeItem(at: reminder.soundURL)
    }

    func delete(_ reminder: VoiceReminder) {
        if VoicePlayer.shared.playingURL == reminder.recordingURL { VoicePlayer.shared.stop() }
        AlertCenter.cancel(reminder.id)
        reminders.removeAll { $0.id == reminder.id }
        save()
        try? FileManager.default.removeItem(at: reminder.recordingURL)
        try? FileManager.default.removeItem(at: reminder.soundURL)
    }

    func deletePast() {
        for reminder in past { delete(reminder) }
    }

    // MARK: Escuchar

    /// Se llama al tocar una alarma o una notificación. Si la app aún se está abriendo, espera.
    func listen(to id: UUID) {
        pendingListen = id
        NSLog("PRUEBA escuchar: estado \(UIApplication.shared.applicationState.rawValue)")
        if UIApplication.shared.applicationState == .active { playPending() }
    }

    private func playPending() {
        guard let id = pendingListen else { return }
        pendingListen = nil
        if let reminder = reminders.first(where: { $0.id == id }) {
            VoicePlayer.shared.play(reminder.recordingURL)
        }
    }

    // MARK: Mantener todo al día

    func tick() {
        now = Date()
    }

    /// Al abrir la app: comprueba que el iPhone tiene programados todos los avisos pendientes.
    func refresh() async {
        tick()
        playPending()
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let style = await AlertCenter.authorizedStyle(preferred: Preferences.style, askIfNeeded: false)
        activeStyle = style
        canAlert = style != nil || upcoming.isEmpty
        if style != nil {
            let scheduled = await AlertCenter.scheduledIDs()
            for reminder in upcoming where !scheduled.contains(reminder.id) {
                await schedule(reminder, askIfNeeded: false)
            }
        }
        await scheduleExpiryWarning()
        removeUnusedSounds()
    }

    /// Al cambiar cómo avisa la app.
    func rescheduleAll() async {
        for reminder in upcoming { await schedule(reminder, askIfNeeded: true) }
        await scheduleExpiryWarning()
    }

    /// Al cambiar cuántas veces suena: hay que volver a preparar los sonidos.
    func rebuildSounds() async {
        for reminder in upcoming {
            guard let sound = try? await makeSound(for: reminder),
                  let index = reminders.firstIndex(where: { $0.id == reminder.id })
            else { continue }
            reminders[index].sound = sound
            await schedule(reminders[index], askIfNeeded: false)
            try? FileManager.default.removeItem(at: reminder.soundURL)
        }
        save()
    }

    /// Programa una prueba con la última grabación, para oír cómo suena de verdad.
    func test(after seconds: TimeInterval) async -> Bool {
        guard let reminder = reminders.max(by: { $0.createdAt < $1.createdAt }),
              let sound = try? await makeSound(for: reminder)
        else { return false }
        let request = AlertRequest(
            id: UUID(),
            title: "Prueba: \(reminder.displayTitle)",
            body: "Toca para escucharlo",
            date: Date().addingTimeInterval(seconds),
            sound: sound,
            reminderID: reminder.id
        )
        do {
            activeStyle = try await AlertCenter.schedule(request, preferred: Preferences.style, askIfNeeded: true)
            return true
        } catch {
            return false
        }
    }

    // MARK: Interno

    private func schedule(_ reminder: VoiceReminder, askIfNeeded: Bool) async {
        let request = AlertRequest(
            id: reminder.id,
            title: reminder.displayTitle,
            body: "Toca para escucharlo",
            date: reminder.date,
            sound: reminder.sound,
            reminderID: reminder.id
        )
        do {
            activeStyle = try await AlertCenter.schedule(
                request,
                preferred: Preferences.style,
                askIfNeeded: askIfNeeded
            )
            canAlert = true
        } catch {
            activeStyle = nil
            canAlert = false
        }
    }

    func scheduleExpiryWarning() async {
        AlertCenter.cancel(Self.expiryAlertID)
        guard Preferences.warnsAboutExpiry,
              let expiry = AppExpiry.date,
              let date = AppExpiry.warningDate(for: expiry)
        else { return }
        let request = AlertRequest(
            id: Self.expiryAlertID,
            title: "Mañana caduca Avisos",
            body: "Vuelve a instalarla desde el ordenador para que tus avisos sigan sonando.",
            date: date,
            sound: nil,
            reminderID: nil
        )
        _ = try? await AlertCenter.schedule(request, preferred: Preferences.style, askIfNeeded: false)
    }

    /// Cada versión del sonido lleva un nombre nuevo: iOS puede recordar el sonido de un nombre ya usado.
    private func makeSound(for reminder: VoiceReminder) async throws -> String {
        let name = "aviso-\(UUID().uuidString).caf"
        let source = reminder.recordingURL
        let destination = Folders.sounds.appendingPathComponent(name)
        let repeats = Preferences.repeats
        try await Task.detached(priority: .userInitiated) {
            try AlertSound.build(from: source, to: destination, repeats: repeats)
        }.value
        return name
    }

    /// Borra los sonidos de las pruebas y los que hayan quedado sueltos.
    private func removeUnusedSounds() {
        let manager = FileManager.default
        let used = Set(reminders.map(\.sound))
        let files = (try? manager.contentsOfDirectory(
            at: Folders.sounds,
            includingPropertiesForKeys: [.creationDateKey]
        )) ?? []
        for file in files where file.lastPathComponent.hasPrefix("aviso-") && !used.contains(file.lastPathComponent) {
            let created = (try? file.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast
            if Date().timeIntervalSince(created) > 60 * 60 { try? manager.removeItem(at: file) }
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(reminders) else { return }
        try? data.write(to: Folders.database, options: .atomic)
    }
}

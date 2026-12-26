import SwiftUI

/// Cambiar el nombre, el día o la hora de un aviso, o volver a programar uno que ya sonó.
struct EditReminderView: View {
    let reminder: VoiceReminder

    @EnvironmentObject private var store: ReminderStore
    @EnvironmentObject private var player: VoicePlayer
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var date: Date
    @State private var isSaving = false
    @State private var failure: String?

    init(reminder: VoiceReminder) {
        self.reminder = reminder
        _title = State(initialValue: reminder.title)
        _date = State(initialValue: reminder.date > Date() ? reminder.date : Date.suggested())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        PlayButton(url: reminder.recordingURL)
                        Text("Tu grabación")
                        Spacer()
                        Text(reminder.duration.clockText).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    TextField("Nombre (opcional)", text: $title)
                }
                WhenSection(date: $date)
                Section {
                    Button("Borrar aviso", role: .destructive) {
                        store.delete(reminder)
                        dismiss()
                    }
                }
            }
            .navigationTitle(reminder.displayTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                SaveButton(title: "Guardar", date: date, isSaving: isSaving) { save() }
            }
        }
        .onDisappear { player.stop() }
        .alert("No se ha podido guardar", isPresented: hasFailure) {
            Button("Vale", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
    }

    private var hasFailure: Binding<Bool> {
        Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })
    }

    private func save() {
        isSaving = true
        Task {
            do {
                try await store.update(reminder, title: title, date: date)
                dismiss()
            } catch {
                failure = error.localizedDescription
                isSaving = false
            }
        }
    }
}

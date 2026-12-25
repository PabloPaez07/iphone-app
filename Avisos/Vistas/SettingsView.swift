import SwiftUI

struct SettingsView: View {
    private enum TestState { case idle, scheduled, failed }

    @EnvironmentObject private var store: ReminderStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Preferences.styleKey) private var style = AlertStyle.alarm
    @AppStorage(Preferences.repeatsKey) private var repeats = RepeatCount.threeTimes
    @AppStorage(Preferences.expiryWarningKey) private var warnsAboutExpiry = true
    @State private var testState = TestState.idle

    var body: some View {
        NavigationStack {
            Form {
                if AlarmScheduler.isSupported {
                    Section {
                        Picker("Cómo te avisa", selection: $style) {
                            ForEach(AlertStyle.allCases) { Text($0.title).tag($0) }
                        }
                    } footer: {
                        Text(styleText)
                    }
                }

                Section {
                    Picker("Cuántas veces suena", selection: $repeats) {
                        ForEach(RepeatCount.allCases) { Text($0.title).tag($0) }
                    }
                } footer: {
                    Text("iOS no deja que un sonido propio dure más de 30 segundos.")
                }

                Section {
                    Button("Probar dentro de 10 segundos") {
                        Task { testState = await store.test(after: 10) ? .scheduled : .failed }
                    }
                    .disabled(store.reminders.isEmpty)
                } footer: {
                    Text(testText)
                }

                if let expiry = AppExpiry.date {
                    Section {
                        LabeledContent("Caduca", value: expiry.fullText(relativeTo: store.now))
                        Toggle("Avisarme el día antes", isOn: $warnsAboutExpiry)
                    } header: {
                        Text("Esta copia de la app")
                    } footer: {
                        Text("Para renovarla, instálala otra vez desde el ordenador sin borrarla antes. Tus avisos se conservan.")
                    }
                }
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
        }
        .onChange(of: style) { Task { await store.rescheduleAll() } }
        .onChange(of: repeats) { Task { await store.rebuildSounds() } }
        .onChange(of: warnsAboutExpiry) { Task { await store.scheduleExpiryWarning() } }
    }

    private var styleText: String {
        guard style == .alarm, store.activeStyle == .notification else { return style.explanation }
        return "Avisos no tiene permiso para usar alarmas, así que por ahora te avisa con notificaciones. Puedes dárselo en los Ajustes del iPhone."
    }

    private var testText: String {
        if store.reminders.isEmpty { return "Graba antes un aviso y podrás oír aquí cómo suena." }
        switch testState {
        case .idle:
            return "Usa tu última grabación. Bloquea el iPhone y espera."
        case .scheduled:
            return store.activeStyle == .alarm
                ? "Bloquea el iPhone ahora. Si oyes un tono en vez de tu voz, elige arriba «Notificación»."
                : "Bloquea el iPhone ahora y comprueba que no está en silencio."
        case .failed:
            return "No se ha podido programar. Revisa los permisos de Avisos en los Ajustes del iPhone."
        }
    }
}

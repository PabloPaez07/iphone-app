import SwiftUI

/// Pantalla principal: tus avisos, ordenados por día, y el botón de grabar.
struct HomeView: View {
    @EnvironmentObject private var store: ReminderStore
    @State private var editing: VoiceReminder?
    @State private var showsSettings = false

    var body: some View {
        NavigationStack {
            List {
                if !store.canAlert { PermissionNotice() }
                if let expiry = AppExpiry.date, expiry.timeIntervalSince(store.now) < 2 * 24 * 60 * 60 {
                    ExpiryNotice(date: expiry)
                }
                ForEach(store.upcomingByDay) { day in
                    Section(day.date.dayText(relativeTo: store.now)) {
                        ForEach(day.reminders) { row(for: $0, isPast: false) }
                    }
                }
                if !store.past.isEmpty {
                    Section("Ya han sonado") {
                        ForEach(store.past) { row(for: $0, isPast: true) }
                        Button("Borrar los que ya han sonado", role: .destructive) { store.deletePast() }
                    }
                }
            }
            .overlay {
                if store.reminders.isEmpty { EmptyHome() }
            }
            .navigationTitle("Avisos")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showsSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Ajustes")
                }
            }
            .safeAreaInset(edge: .bottom) {
                WideButton(title: "Grabar aviso", systemImage: "mic.fill") { store.isRecording = true }
            }
        }
        .sheet(isPresented: $store.isRecording) { NewReminderView() }
        .sheet(item: $editing) { EditReminderView(reminder: $0) }
        .sheet(isPresented: $showsSettings) { SettingsView() }
        .onChange(of: store.isRecording) { _, isRecording in
            // El botón de acción puede pedir grabar con otra pantalla abierta.
            if isRecording {
                editing = nil
                showsSettings = false
            }
        }
        .task {
            await store.refresh()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                store.tick()
            }
        }
    }

    private func row(for reminder: VoiceReminder, isPast: Bool) -> some View {
        ReminderRow(reminder: reminder, isPast: isPast, now: store.now)
            .contentShape(Rectangle())
            .onTapGesture { editing = reminder }
            .swipeActions {
                Button("Borrar", systemImage: "trash", role: .destructive) { store.delete(reminder) }
            }
    }
}

private struct ReminderRow: View {
    let reminder: VoiceReminder
    let isPast: Bool
    let now: Date

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isPast ? reminder.date.fullText(relativeTo: now) : reminder.date.timeText)
                    .font(isPast ? .subheadline : .system(.title, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(isPast ? .secondary : .primary)
                Text(reminder.displayTitle)
                    .font(.body)
                    .foregroundStyle(isPast ? .secondary : .primary)
            }
            Spacer(minLength: 0)
            PlayButton(url: reminder.recordingURL)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Toca para cambiarlo")
    }
}

private struct EmptyHome: View {
    var body: some View {
        ContentUnavailableView {
            Label("Graba tu primer aviso", systemImage: "waveform")
        } description: {
            Text("Di lo que tienes que recordar, elige el día y la hora, y sonará con tu voz.")
        }
    }
}

private struct PermissionNotice: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label("Tus avisos no van a sonar", systemImage: "bell.slash.fill").font(.headline)
                Text("Avisos no tiene permiso para usar alarmas ni notificaciones.")
                    .foregroundStyle(.secondary)
                Button("Abrir Ajustes") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(.borderless)
            }
            .padding(.vertical, 4)
        }
    }
}

private struct ExpiryNotice: View {
    let date: Date

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label("La app caduca pronto", systemImage: "hourglass").font(.headline)
                Text("\(date.fullText()). Vuelve a instalarla desde el ordenador, sin borrarla, y seguirás teniendo tus avisos.")
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }
}

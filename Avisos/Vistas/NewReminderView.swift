import SwiftUI

/// Grabar un aviso y elegir cuándo suena. Empieza a grabar nada más abrirse.
struct NewReminderView: View {
    @EnvironmentObject private var store: ReminderStore
    @EnvironmentObject private var player: VoicePlayer
    @Environment(\.dismiss) private var dismiss
    @StateObject private var recorder = VoiceRecorder()

    @State private var title = ""
    @State private var date = Date.suggested()
    @State private var isSaving = false
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(recorder.state == .finished ? "Nuevo aviso" : "")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancelar") { dismiss() }
                    }
                }
        }
        .interactiveDismissDisabled()
        .task { await recorder.start() }
        .onDisappear {
            player.stop()
            recorder.discard()
        }
        .alert("No se ha podido guardar", isPresented: hasFailure) {
            Button("Vale", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch recorder.state {
        case .ready, .recording:
            RecordingStage(recorder: recorder)
        case .finished:
            form
        case .tooShort:
            message("No se ha oído nada", "La grabación era demasiado corta.", image: "waveform.slash")
        case .noPermission:
            MicrophoneNotice()
        case .failed:
            message("No se ha podido grabar", "Puede que otra app esté usando el micrófono.", image: "mic.slash")
        }
    }

    private var form: some View {
        Form {
            Section {
                if let url = recorder.fileURL {
                    HStack(spacing: 12) {
                        PlayButton(url: url)
                        Waveform(levels: recorder.levels, fitsAll: true).frame(height: 36)
                        Text(recorder.elapsed.clockText).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                }
                Button("Grabar otra vez") { recordAgain() }
                TextField("Nombre (opcional)", text: $title)
            }
            WhenSection(date: $date)
        }
        .safeAreaInset(edge: .bottom) {
            SaveButton(title: "Programar", date: date, isSaving: isSaving) { save() }
        }
    }

    private func message(_ title: String, _ text: String, image: String) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: image)
        } description: {
            Text(text)
        } actions: {
            Button("Grabar otra vez") { recordAgain() }.buttonStyle(.borderedProminent)
        }
    }

    private var hasFailure: Binding<Bool> {
        Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })
    }

    private func recordAgain() {
        player.stop()
        Task { await recorder.start() }
    }

    private func save() {
        guard let url = recorder.fileURL else { return }
        player.stop()
        isSaving = true
        Task {
            do {
                try await store.create(from: url, duration: recorder.elapsed, title: title, date: date)
                dismiss()
            } catch {
                failure = error.localizedDescription
                isSaving = false
            }
        }
    }
}

private struct RecordingStage: View {
    @ObservedObject var recorder: VoiceRecorder

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            Text(recorder.elapsed.clockText)
                .font(.system(size: 80, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Waveform(levels: recorder.levels)
                .frame(height: 110)
                .padding(.horizontal, 24)
            Text(hint)
                .font(.title3)
                .foregroundStyle(.secondary)
            Spacer()
            Button { recorder.stop() } label: {
                RoundedRectangle(cornerRadius: 8)
                    .fill(.white)
                    .frame(width: 34, height: 34)
                    .frame(width: 88, height: 88)
                    .background(Color.accentColor, in: Circle())
            }
            .disabled(recorder.state != .recording)
            .accessibilityLabel("Terminar de grabar")
            .padding(.bottom, 40)
        }
        .frame(maxWidth: .infinity)
    }

    private var hint: String {
        let seconds = Int(recorder.remaining.rounded(.up))
        guard seconds <= 10 else { return "Di lo que quieres recordar" }
        return seconds == 1 ? "Queda 1 segundo" : "Quedan \(seconds) segundos"
    }
}

private struct MicrophoneNotice: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        ContentUnavailableView {
            Label("Falta el permiso del micrófono", systemImage: "mic.slash")
        } description: {
            Text("Actívalo en Ajustes para poder grabar tus avisos.")
        } actions: {
            Button("Abrir Ajustes") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

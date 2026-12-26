import SwiftUI

/// Botón ancho para la acción principal de cada pantalla.
struct WideButton: View {
    let title: String
    var subtitle: String?
    var systemImage: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                if let systemImage {
                    Label(title, systemImage: systemImage).font(.headline)
                } else {
                    Text(title).font(.headline)
                }
                if let subtitle {
                    Text(subtitle).font(.subheadline)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
}

/// Reproduce o para una grabación.
struct PlayButton: View {
    let url: URL
    @EnvironmentObject private var player: VoicePlayer

    private var isPlaying: Bool { player.playingURL == url }

    var body: some View {
        Button { player.toggle(url) } label: {
            Image(systemName: isPlaying ? "stop.circle.fill" : "play.circle.fill")
                .font(.system(size: 36))
                .symbolRenderingMode(.hierarchical)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(isPlaying ? "Parar" : "Escuchar")
    }
}

/// La onda de tu voz. Mientras grabas, avanza de derecha a izquierda.
struct Waveform: View {
    let levels: [CGFloat]
    /// Encaja toda la grabación en el ancho disponible.
    var fitsAll = false

    private let barWidth: CGFloat = 4
    private let gap: CGFloat = 3

    var body: some View {
        Canvas { context, size in
            let capacity = max(1, Int(size.width / (barWidth + gap)))
            let bars = fitsAll ? Self.condense(levels, to: capacity) : Array(levels.suffix(capacity))
            var x = fitsAll ? 0 : size.width - CGFloat(bars.count) * (barWidth + gap)
            for level in bars {
                let height = max(barWidth, level * size.height)
                let bar = CGRect(x: x, y: (size.height - height) / 2, width: barWidth, height: height)
                context.fill(Path(roundedRect: bar, cornerRadius: barWidth / 2), with: .color(.accentColor))
                x += barWidth + gap
            }
        }
        .accessibilityHidden(true)
    }

    /// Resume los niveles en `count` barras, quedándose con el más alto de cada tramo.
    static func condense(_ levels: [CGFloat], to count: Int) -> [CGFloat] {
        guard count > 0, levels.count > count else { return levels }
        return (0..<count).map { index in
            let start = index * levels.count / count
            let end = max(start + 1, (index + 1) * levels.count / count)
            return levels[start..<end].max() ?? 0
        }
    }
}

/// Elegir día y hora: unos cuantos atajos y, para lo demás, el calendario y el reloj de iOS.
struct WhenSection: View {
    @Binding var date: Date
    @State private var quickTimes = QuickTime.options()

    var body: some View {
        Section("Cuándo suena") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickTimes) { option in
                        Button(option.title) { date = option.date }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                            .tint(date == option.date ? Color.accentColor : Color.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            DatePicker(
                "Día",
                selection: $date,
                in: Calendar.spanish.startOfDay(for: Date())...,
                displayedComponents: .date
            )
            // Sin límite: así se puede poner la hora antes que el día. Al guardar se comprueba.
            DatePicker("Hora", selection: $date, displayedComponents: .hourAndMinute)
        }
    }
}

/// Botón para guardar, que dice cuándo va a sonar el aviso.
struct SaveButton: View {
    let title: String
    let date: Date
    let isSaving: Bool
    let action: () -> Void

    private var isPast: Bool { date.atStartOfMinute <= Date() }

    var body: some View {
        WideButton(title: title, subtitle: isPast ? "Esa hora ya ha pasado" : date.fullText(), action: action)
            .disabled(isPast || isSaving)
    }
}

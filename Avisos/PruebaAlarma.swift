import AVFoundation

/// Solo para diagnóstico: programa una alarma con o sin sonido propio y con o sin botón.
@MainActor
enum PruebaAlarma {
    static func run() async {
        guard let mode = UserDefaults.standard.string(forKey: "PRUEBA") else { return }
        var sound: String?
        if mode.contains("propio") {
            let name = "aviso-prueba-\(UUID().uuidString.prefix(6)).caf"
            let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 88_200)!
            buffer.frameLength = 88_200
            for i in 0..<88_200 { buffer.floatChannelData![0][i] = sin(Float(i) * 0.06) * 0.3 }
            let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44_100.0, AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false]
            do {
                let file = try AVAudioFile(forWriting: Folders.sounds.appendingPathComponent(name), settings: settings)
                try file.write(from: buffer)
            } catch { NSLog("PRUEBA \(mode): \(error)") }
            sound = name
        }
        let request = AlertRequest(id: UUID(), title: "Ir a comprar", body: "", date: Date().addingTimeInterval(12),
                                   sound: sound, reminderID: mode.contains("boton") ? ReminderStore.shared.reminders.first?.id : nil)
        do {
            let style = try await AlertCenter.schedule(request, preferred: .alarm, askIfNeeded: true)
            NSLog("PRUEBA \(mode): programada como \(style.rawValue), sonido \(sound ?? "normal")")
        } catch { NSLog("PRUEBA \(mode): error \(error)") }
    }
}

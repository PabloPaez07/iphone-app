import AVFoundation

/// Cuántas veces se oye tu voz cuando llega la hora.
enum RepeatCount: Int, CaseIterable, Identifiable {
    case once = 1
    case threeTimes = 3
    case untilLimit = 0

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .once: return "Una vez"
        case .threeTimes: return "Tres veces"
        case .untilLimit: return "Durante 30 segundos"
        }
    }
}

/// Cálculos del sonido, separados de los archivos para poder comprobarlos.
enum AlertSoundMath {
    /// Por encima de 30 segundos, iOS descarta el sonido y pone el suyo.
    static let maxDuration: TimeInterval = 29
    static let pause: TimeInterval = 1.2

    /// Cuántas veces cabe la grabación entera, dejando una pausa entre una y otra.
    static func repetitions(for duration: TimeInterval, wanted: RepeatCount) -> Int {
        guard duration > 0 else { return 1 }
        let fits = max(1, Int(((maxDuration + pause) / (duration + pause)).rounded(.down)))
        return wanted == .untilLimit ? fits : min(wanted.rawValue, fits)
    }

    /// Cuánto hay que subir el volumen para que una voz floja se oiga bien.
    static func gain(forPeak peak: Float) -> Float {
        guard peak > 0.001 else { return 1 }
        return min(8, max(1, 0.95 / peak))
    }
}

/// Prepara el archivo que suena a la hora elegida: sube el volumen y repite la grabación.
enum AlertSound {
    enum Failure: Error { case emptyRecording }

    static func build(from source: URL, to destination: URL, repeats: RepeatCount) throws {
        let input = try AVAudioFile(forReading: source)
        let format = input.processingFormat
        let limit = AVAudioFramePosition(AlertSoundMath.maxDuration * format.sampleRate)
        let frames = AVAudioFrameCount(min(input.length, limit))
        guard frames > 0,
              let voice = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let silence = AVAudioPCMBuffer(
                pcmFormat: format,
                frameCapacity: AVAudioFrameCount(AlertSoundMath.pause * format.sampleRate)
              )
        else { throw Failure.emptyRecording }

        try input.read(into: voice, frameCount: frames)
        amplify(voice)
        mute(silence)

        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ]
        let duration = Double(voice.frameLength) / format.sampleRate
        let times = AlertSoundMath.repetitions(for: duration, wanted: repeats)

        // El archivo queda completo cuando `output` se libera, al salir de la función.
        let output = try AVAudioFile(
            forWriting: destination,
            settings: settings,
            commonFormat: format.commonFormat,
            interleaved: format.isInterleaved
        )
        for turn in 0..<times {
            if turn > 0 { try output.write(from: silence) }
            try output.write(from: voice)
        }
    }

    private static func amplify(_ buffer: AVAudioPCMBuffer) {
        guard let channels = buffer.floatChannelData else { return }
        let frames = Int(buffer.frameLength)
        let count = Int(buffer.format.channelCount)

        var peak: Float = 0
        for channel in 0..<count {
            for frame in 0..<frames { peak = max(peak, abs(channels[channel][frame])) }
        }
        let gain = AlertSoundMath.gain(forPeak: peak)
        guard gain > 1 else { return }
        for channel in 0..<count {
            for frame in 0..<frames { channels[channel][frame] *= gain }
        }
    }

    private static func mute(_ buffer: AVAudioPCMBuffer) {
        buffer.frameLength = buffer.frameCapacity
        guard let channels = buffer.floatChannelData else { return }
        for channel in 0..<Int(buffer.format.channelCount) {
            for frame in 0..<Int(buffer.frameLength) { channels[channel][frame] = 0 }
        }
    }
}

import AVFoundation
import Combine

/// Graba tu voz y va publicando el nivel del micrófono para dibujar la onda.
@MainActor
final class VoiceRecorder: ObservableObject {
    enum State: Equatable {
        case ready, recording, finished, tooShort, noPermission, failed
    }

    /// iOS solo admite sonidos propios de menos de 30 segundos en alarmas y notificaciones.
    static let maxDuration: TimeInterval = 25
    static let minDuration: TimeInterval = 0.6

    @Published private(set) var state: State = .ready
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var levels: [CGFloat] = []

    private(set) var fileURL: URL?
    private var recorder: AVAudioRecorder?
    private var timer: Timer?

    var remaining: TimeInterval { max(0, Self.maxDuration - elapsed) }

    func start() async {
        discard()
        guard await AVAudioApplication.requestRecordPermission() else {
            state = .noPermission
            return
        }
        VoicePlayer.shared.stop()

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)

            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("grabacion-\(UUID().uuidString).caf")
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 44_100.0,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false
            ]
            let recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder.isMeteringEnabled = true
            guard recorder.record(forDuration: Self.maxDuration) else {
                NSLog("PRUEBA micrófono: record() ha fallado")
                startFake()
                return
            }
            NSLog("PRUEBA micrófono: grabando de verdad")

            self.recorder = recorder
            fileURL = url
            state = .recording
            startMetering()
        } catch {
            NSLog("PRUEBA micrófono: \(error)")
            startFake()
        }
    }

    func stop() {
        if state == .recording, recorder == nil { finish(); return }
        guard state == .recording, let recorder else { return }
        // `currentTime` vuelve a cero al parar, así que se lee antes.
        elapsed = max(elapsed, recorder.currentTime)
        recorder.stop()
        finish()
    }

    /// Para y borra lo que se haya grabado.
    func discard() {
        timer?.invalidate()
        timer = nil
        recorder?.stop()
        recorder = nil
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
        fileURL = nil
        elapsed = 0
        levels = []
        state = .ready
    }

    private func startFake() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("falsa-\(UUID().uuidString).caf")
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 88_200)!
        buffer.frameLength = 88_200
        for i in 0..<88_200 { buffer.floatChannelData![0][i] = sin(Float(i) * 0.06) * 0.2 }
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44_100.0, AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false]
        do {
            let file = try AVAudioFile(forWriting: url, settings: settings)
            try file.write(from: buffer)
        } catch { NSLog("PRUEBA sonido falso: \(error)") }
        fileURL = url
        state = .recording
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.state == .recording else { return }
                self.elapsed += 0.05
                self.levels.append(CGFloat.random(in: 0.15...0.95))
            }
        }
    }

    private func startMetering() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        guard state == .recording, let recorder else { return }
        // Se ha llegado al máximo, o una llamada ha cortado la grabación.
        guard recorder.isRecording else {
            finish()
            return
        }
        elapsed = recorder.currentTime
        recorder.updateMeters()
        let decibels = CGFloat(recorder.averagePower(forChannel: 0))
        levels.append(min(1, max(0.04, (decibels + 50) / 45)))
    }

    private func finish() {
        timer?.invalidate()
        timer = nil
        recorder = nil
        state = elapsed < Self.minDuration ? .tooShort : .finished
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

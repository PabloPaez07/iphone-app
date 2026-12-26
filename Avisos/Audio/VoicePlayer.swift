import AVFoundation
import Combine

/// Reproduce las grabaciones dentro de la app, también con el iPhone en silencio.
@MainActor
final class VoicePlayer: NSObject, ObservableObject {
    static let shared = VoicePlayer()

    @Published private(set) var playingURL: URL?
    private var player: AVAudioPlayer?

    func toggle(_ url: URL) {
        if playingURL == url {
            stop()
        } else {
            play(url)
        }
    }

    func play(_ url: URL) {
        stop()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            guard player.play() else { NSLog("PRUEBA reproductor: play() ha fallado"); return }
            NSLog("PRUEBA reproductor: suena \(url.lastPathComponent), \(player.duration) s")
            self.player = player
            playingURL = url
        } catch {
            playingURL = nil
        }
    }

    func stop() {
        guard let player else { return }
        player.stop()
        self.player = nil
        playingURL = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func finished(_ id: ObjectIdentifier) {
        // Puede haber empezado ya otra grabación: solo se para la que ha terminado.
        if let player, ObjectIdentifier(player) == id { stop() }
    }
}

extension VoicePlayer: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(player)
        Task { @MainActor in self.finished(id) }
    }
}

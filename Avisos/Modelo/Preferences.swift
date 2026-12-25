import Foundation

/// Ajustes de la app, guardados en el iPhone.
enum Preferences {
    static let styleKey = "estilo"
    static let repeatsKey = "repeticiones"
    static let expiryWarningKey = "avisarCaducidad"

    @MainActor
    static var style: AlertStyle {
        guard AlarmScheduler.isSupported else { return .notification }
        let saved = UserDefaults.standard.string(forKey: styleKey) ?? ""
        return AlertStyle(rawValue: saved) ?? .alarm
    }

    static var repeats: RepeatCount {
        let saved = UserDefaults.standard.object(forKey: repeatsKey) as? Int
        return saved.flatMap(RepeatCount.init(rawValue:)) ?? .threeTimes
    }

    static var warnsAboutExpiry: Bool {
        UserDefaults.standard.object(forKey: expiryWarningKey) as? Bool ?? true
    }
}

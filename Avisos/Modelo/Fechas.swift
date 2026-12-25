import Foundation

extension Locale {
    static let spanish = Locale(identifier: "es_ES")
}

extension Calendar {
    /// Calendario en español, con la semana empezando en lunes.
    static let spanish: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .spanish
        calendar.firstWeekday = 2
        return calendar
    }()
}

extension Date {
    /// La misma hora con los segundos a cero, para que suene justo al empezar el minuto.
    var atStartOfMinute: Date {
        let parts = Calendar.spanish.dateComponents([.year, .month, .day, .hour, .minute], from: self)
        return Calendar.spanish.date(from: parts) ?? self
    }

    /// Hora que se propone al crear un aviso: dentro de una hora, en minutos redondos.
    static func suggested(from now: Date = Date()) -> Date {
        let step: TimeInterval = 5 * 60
        let target = now.addingTimeInterval(60 * 60).timeIntervalSinceReferenceDate
        return Date(timeIntervalSinceReferenceDate: (target / step).rounded(.up) * step)
    }

    /// «Hoy», «Mañana» o «lunes 28 de diciembre».
    func dayText(relativeTo now: Date = Date()) -> String {
        let calendar = Calendar.spanish
        if calendar.isDate(self, inSameDayAs: now) { return "Hoy" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
           calendar.isDate(self, inSameDayAs: tomorrow) { return "Mañana" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(self, inSameDayAs: yesterday) { return "Ayer" }

        let sameYear = calendar.component(.year, from: self) == calendar.component(.year, from: now)
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = .spanish
        formatter.dateFormat = sameYear ? "EEEE d 'de' MMMM" : "d 'de' MMMM 'de' yyyy"
        let text = formatter.string(from: self)
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// «14:00»
    var timeText: String {
        let formatter = DateFormatter()
        formatter.calendar = .spanish
        formatter.locale = .spanish
        formatter.dateFormat = "H:mm"
        return formatter.string(from: self)
    }

    /// «Mañana a las 14:00»
    func fullText(relativeTo now: Date = Date()) -> String {
        let hour = Calendar.spanish.component(.hour, from: self)
        return "\(dayText(relativeTo: now)) a \(hour == 1 ? "la" : "las") \(timeText)"
    }
}

/// Atajos para elegir la hora con un toque.
struct QuickTime: Identifiable, Hashable {
    let title: String
    let date: Date
    var id: String { title }

    static func options(from now: Date = Date()) -> [QuickTime] {
        let calendar = Calendar.spanish
        var options = [
            QuickTime(title: "En 10 min", date: now.addingTimeInterval(10 * 60).atStartOfMinute),
            QuickTime(title: "En 1 hora", date: now.addingTimeInterval(60 * 60).atStartOfMinute)
        ]
        if let evening = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: now),
           evening.timeIntervalSince(now) > 60 * 60 {
            options.append(QuickTime(title: "Hoy 19:00", date: evening))
        }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) {
            for hour in [9, 14] {
                if let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: tomorrow) {
                    options.append(QuickTime(title: "Mañana \(hour):00", date: date))
                }
            }
        }
        return options
    }
}

extension TimeInterval {
    /// «0:07»
    var clockText: String {
        let seconds = max(0, Int(self.rounded()))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

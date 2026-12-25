import Foundation

/// Las apps instaladas con una cuenta gratuita de Apple dejan de abrirse a los 7 días.
/// La fecha exacta viene dentro del permiso con el que se firmó la app.
enum AppExpiry {
    static let date: Date? = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return expirationDate(in: data)
    }()

    /// El permiso es un archivo firmado que lleva dentro, tal cual, una lista de propiedades XML.
    static func expirationDate(in data: Data) -> Date? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                from: data.subdata(in: start.lowerBound..<end.upperBound),
                options: [],
                format: nil
              )
        else { return nil }
        return (plist as? [String: Any])?["ExpirationDate"] as? Date
    }

    /// Cuándo recordar que hay que renovarla: un día antes, a una hora razonable.
    static func warningDate(for expiry: Date, now: Date = Date()) -> Date? {
        let calendar = Calendar.spanish
        guard let dayBefore = calendar.date(byAdding: .day, value: -1, to: expiry),
              let evening = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: dayBefore)
        else { return nil }
        return evening > now ? evening : nil
    }
}

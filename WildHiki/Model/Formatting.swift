import Foundation
import CoreLocation


let appLocale = Locale(identifier: "fr_CH")

func durationString(_ minutes: Int) -> String {
    "\(minutes / 60) h \(String(format: "%02d", minutes % 60)) min"
}

func numberText(_ value: Double, maxDecimals: Int) -> String {
    value.formatted(.number.precision(.fractionLength(0...maxDecimals)).locale(appLocale))
}

func metersText(_ value: Double) -> String {
    "\(Int(value.rounded()).formatted(.number.locale(appLocale))) m"
}

func coordText(_ c: CLLocationCoordinate2D) -> String {
    String(format: "(%.6f, %.6f)", c.latitude, c.longitude)
}

nonisolated func posixFormatter(_ format: String) -> DateFormatter {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = format
    return f
}

extension Hike {
    var distanceText: String { "\(numberText(distanceKm, maxDecimals: 2)) km" }
    var ascentText: String { "\(numberText(ascent, maxDecimals: 1)) m" }
    var descentText: String { "\(numberText(descent, maxDecimals: 1)) m" }
}

extension Date {
    var longText: String {
        let s = formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(appLocale))
        return s.prefix(1).uppercased() + s.dropFirst()
    }
    var shortText: String {
        formatted(.dateTime.day().month(.abbreviated).year().locale(appLocale))
    }
    var monthShortText: String {
        formatted(.dateTime.month(.abbreviated).locale(appLocale))
    }
    var fileDayText: String {
        posixFormatter("yyyy-MM-dd").string(from: self)
    }
    var fileStampText: String {
        posixFormatter("yyyy-MM-dd-HHmmss").string(from: self)
    }
    var timeText: String {
        formatted(.dateTime.hour().minute().locale(appLocale))
    }
    var shortDateTimeText: String {
        formatted(.dateTime.day().month(.abbreviated).year().hour().minute().locale(appLocale))
    }
}

func coordinateDisplayText(_ text: String) -> String {
    text.trimmingCharacters(in: CharacterSet(charactersIn: "() "))
}

func coordinate(from text: String) -> CLLocationCoordinate2D? {
    let cleaned = text
        .replacingOccurrences(of: "(", with: " ")
        .replacingOccurrences(of: ")", with: " ")
        .replacingOccurrences(of: ";", with: " ")
    var parts = cleaned.split(whereSeparator: \.isWhitespace)
        .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ",")) }
        .filter { !$0.isEmpty }
    let separatedByCommaOnly = parts.count == 1
    if separatedByCommaOnly {
        parts = parts[0].split(separator: ",").map(String.init)
    }
    guard parts.count == 2 else { return nil }
    // Sans espace entre les deux nombres, la virgule est ambiguë : « 46,9 » pourrait être un seul nombre.
    if separatedByCommaOnly, !parts.contains(where: { $0.contains(".") }) { return nil }
    let numbers = parts.map { $0.replacingOccurrences(of: ",", with: ".") }
    guard let lat = Double(numbers[0]), let lon = Double(numbers[1]),
          abs(lat) <= 90, abs(lon) <= 180 else { return nil }
    return CLLocationCoordinate2D(latitude: lat, longitude: lon)
}

extension Hike {
    func dateAndCanton(long: Bool = false) -> String {
        [long ? date.longText : date.shortText, canton]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}

extension ProfilePoint {
    var hoverLabel: String {
        var text = "\(numberText(km, maxDecimals: 1)) km · \(metersText(ele))"
        if let time { text += " · " + time.timeText }
        return text
    }

    var elevationLabel: String {
        var text = metersText(ele)
        if let time { text += " · " + time.timeText }
        return text
    }
}

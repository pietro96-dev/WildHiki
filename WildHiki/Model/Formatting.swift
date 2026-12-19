import Foundation
import CoreLocation


let appLocale = Locale(identifier: Locale.preferredLanguages.first ?? "fr_CH")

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

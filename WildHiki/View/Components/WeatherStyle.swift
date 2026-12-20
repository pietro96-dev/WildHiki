import SwiftUI

extension Hike {
    var weatherColor: Color {
        let icon = weatherIcon
        if icon.contains("bolt") { return .purple }
        if icon.contains("snow") { return .teal }
        if icon.contains("rain") || icon.contains("drizzle") || icon.contains("heavy") { return .blue }
        if icon.contains("sun") { return .orange }
        if icon.contains("cloud") || icon.contains("fog") { return .gray }
        return .secondary
    }
}

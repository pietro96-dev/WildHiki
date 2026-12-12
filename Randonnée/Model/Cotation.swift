import SwiftUI
import AppKit

enum Cotation {
    nonisolated static func level(_ difficulty: String) -> Int {
        difficulty.split(separator: "/").last
            .flatMap { $0.dropFirst().first?.wholeNumberValue } ?? 1
    }

    nonisolated private static func rgb(forLevel level: Int) -> (r: Double, g: Double, b: Double) {
        switch level {
        case 1: return (0.98, 0.80, 0.10)      // jaune : T1
        case 2, 3: return (0.88, 0.15, 0.15)   // rouge : T2 et T3
        default: return (0.10, 0.35, 0.80)     // bleu : T4 et plus
        }
    }

    static func color(forLevel level: Int) -> Color {
        let c = rgb(forLevel: level)
        return Color(red: c.r, green: c.g, blue: c.b)
    }

    static func nsColor(forLevel level: Int) -> NSColor {
        let c = rgb(forLevel: level)
        return NSColor(red: c.r, green: c.g, blue: c.b, alpha: 1)
    }

    static func textColor(forLevel level: Int) -> Color {
        level == 1 ? Color.black.opacity(0.8) : .white
    }
}

func difficultyColor(for difficulty: String) -> Color {
    Cotation.color(forLevel: Cotation.level(difficulty))
}

func difficultyTextColor(for difficulty: String) -> Color {
    Cotation.textColor(forLevel: Cotation.level(difficulty))
}

func cotationNSColor(_ level: Int) -> NSColor {
    Cotation.nsColor(forLevel: level)
}

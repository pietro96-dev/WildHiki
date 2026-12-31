import SwiftUI
import AppKit

enum Cotation {
    nonisolated static let all = ["T1", "T1/T2", "T2", "T2/T3", "T3",
                                  "T3/T4", "T4", "T4/T5", "T5", "T6"]
    
    /// Niveaux simples (T1 à T6), sans les cotations composées comme T3/T4.
    static let basic = Cotation.all.filter { !$0.contains("/") }
    
    nonisolated static func level(_ difficulty: String) -> Int {
        guard let last = difficulty.split(separator: "/").last,
              let digit = last.dropFirst().first?.wholeNumberValue
                else { return 1 }
        return digit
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
    
    static func color(for difficulty: String) -> Color {
        color(forLevel: level(difficulty))
    }
    
    static func textColor(for difficulty: String) -> Color {
        textColor(forLevel: level(difficulty))
    }
}

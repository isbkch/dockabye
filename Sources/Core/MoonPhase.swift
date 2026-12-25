import Foundation

/// Tonight's moon, good to a few hours, which is plenty for a nursery window.
enum MoonPhase {
    static let synodicMonth = 29.530588853
    /// 0 new, 0.25 first quarter, 0.5 full, 0.75 last quarter.
    static func fraction(on date: Date) -> Double {
        let knownNewMoon = Date(timeIntervalSince1970: 947_182_440) // 2000-01-06 18:14 UTC
        let days = date.timeIntervalSince(knownNewMoon) / 86_400
        let f = (days / synodicMonth).truncatingRemainder(dividingBy: 1)
        return f < 0 ? f + 1 : f
    }

    static func name(_ f: Double) -> String {
        switch f {
        case ..<0.03, 0.97...: "a new moon"
        case ..<0.22: "a young moon"
        case ..<0.28: "a half moon"
        case ..<0.47: "a growing moon"
        case ..<0.53: "a full moon"
        case ..<0.72: "a sleepy moon"
        case ..<0.78: "a half moon"
        default: "an old moon"
        }
    }
}

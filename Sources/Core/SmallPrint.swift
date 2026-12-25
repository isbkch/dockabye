import Foundation

/// Things the Mac truthfully knows about a running app, no permission needed.
struct AppFacts: Equatable, Sendable {
    var launched: Date?
    var windows = 0
    var memory: UInt64 = 0
    var cpuSeconds: Double = 0
    var keepsMacAwake = false
}

/// The line for the grown-up. Every word is measured, never generated.
enum SmallPrint {
    static func text(_ f: AppFacts, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String? {
        var parts: [String] = []
        if let launched = f.launched, let up = uptime(since: launched, now: now, calendar: calendar, locale: locale) { parts.append(up) }
        if f.keepsMacAwake { parts.append("won’t let the Mac sleep") }
        if f.windows >= 2 { parts.append("\(Rhyme.word(f.windows)) windows open") }
        if f.cpuSeconds >= 3600 {
            let h = Int((f.cpuSeconds / 3600).rounded())
            parts.append(h == 1 ? "an hour of hard thinking" : "\(Rhyme.word(h)) hours of hard thinking")
        }
        if f.memory >= 250_000_000 { parts.append("\(meal(f.memory, locale: locale)) for dinner") }
        guard !parts.isEmpty else { return nil }
        return Rhyme.capital(parts.prefix(3).joined(separator: ", ")) + "."
    }

    static func uptime(since launched: Date, now: Date, calendar: Calendar, locale: Locale) -> String? {
        let s = now.timeIntervalSince(launched)
        guard s >= 0 else { return nil }
        if s < 90 { return "only just got up" }
        if s < 3600 { return "up for \(Rhyme.word(Int(s / 60))) minutes" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: launched), to: calendar.startOfDay(for: now)).day ?? 0
        if days == 0 {
            let f = DateFormatter()
            f.locale = locale
            f.calendar = calendar
            f.timeZone = calendar.timeZone
            f.timeStyle = .short
            f.dateStyle = .none
            return "up since \(f.string(from: launched))"
        }
        if days == 1 { return "up since yesterday" }
        return "up for \(Rhyme.word(days)) days"
    }

    static func meal(_ bytes: UInt64, locale: Locale) -> String {
        let gb = Double(bytes) / 1_000_000_000
        if gb >= 0.95 {
            return gb.formatted(.number.precision(.fractionLength(gb >= 10 ? 0 : 1)).locale(locale)) + " GB"
        }
        return "\(Int((Double(bytes) / 10_000_000).rounded()) * 10) MB"
    }
}

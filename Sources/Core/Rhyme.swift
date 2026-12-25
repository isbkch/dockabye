import Foundation

/// The words on the wall.
struct Page: Equatable {
    var line: String
    var second: String?
    var smallPrint: String?
}

enum Rhyme {
    private static let units = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
                                "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
    private static let tens = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]

    static func word(_ n: Int) -> String {
        guard n >= 0, n < 100 else { return "\(n)" }
        if n < 20 { return units[n] }
        return n % 10 == 0 ? tens[n / 10] : "\(tens[n / 10])-\(units[n % 10])"
    }

    static func capital(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    static func opening(awake: Int, asleep: Int = 0) -> Page {
        if awake > 0, asleep > 0 {
            return Page(line: "There were \(word(awake + asleep)) in the bed,",
                        second: awake == 1 ? "and the little one said, “I’m not tired!”" : "and \(word(awake)) of them said, “We’re not tired!”")
        }
        return switch awake {
        case 0: Page(line: "Nobody’s in bed.", second: "What a good, quiet Mac.")
        case 1: Page(line: "There was one in the bed,", second: "and the little one said, “I’m not tired!”")
        default: Page(line: "There were \(word(awake)) in the bed,", second: "and the little one said, “We’re not tired!”")
        }
    }

    static func tucked(name: String, line: String, left: Int, print: String?) -> Page {
        let count = left == 0 ? "That’s everybody." : left == 1 ? "One still up." : "\(capital(word(left))) still up."
        return Page(line: "Night night, \(name).", second: "You \(line)",
                    smallPrint: [print, count].compactMap { $0 }.joined(separator: " "))
    }

    static func woke(name: String, awake: Int) -> Page {
        Page(line: "\(name) is up again!", second: awake == 1 ? "Just the one, wide awake." : "That makes \(word(awake)).")
    }

    static func joined(name: String) -> Page {
        Page(line: "Budge up!", second: "\(name) just climbed in.")
    }

    static func left(name: String) -> Page {
        Page(line: "\(name) went home.", second: "More room for everybody else.")
    }

    static func refused(name: String) -> Page {
        Page(line: "\(name) won’t lie down.", second: "It wants to ask a grown-up something.",
             smallPrint: "It may be asking about unsaved work. Answer it and try again, or right-click to let it stay up late.")
    }

    static func staysUp(name: String) -> Page {
        Page(line: "\(name) may stay up late.", second: "Under the covers, with a torch.",
             smallPrint: "It keeps running and is left out every night until you change it.")
    }

    static func mustSleep(name: String) -> Page {
        Page(line: "Back to normal bedtime, \(name).", second: "Torch off, please.")
    }

    static let allLate = Page(line: "Everybody’s staying up.", second: "Not much of a bedtime, is it?")

    static func allAsleep(lateOnes: Int, sleeps: LightsOut) -> Page {
        let small = switch sleeps {
        case .display: "Click the lamp or press any key. The display goes to sleep."
        case .mac: "Click the lamp or press any key. The Mac goes to sleep."
        case .nothing: "Click the lamp or press any key."
        }
        return Page(line: lateOnes == 0 ? "Everybody’s asleep." : "Nearly everybody’s asleep.", second: "Who’s turning off the lamp?", smallPrint: small)
    }

    static func lightsOut(child: String, seconds: Int?, sleeps: LightsOut) -> Page {
        let c = child.trimmingCharacters(in: .whitespacesAndNewlines)
        let small: String? = seconds.map { s in
            let who = sleeps == .mac ? "The Mac" : "The display"
            return s > 0 ? "\(who) sleeps in \(s). Press Escape to stay up." : "Tonight’s square is on the quilt."
        } ?? "Tonight’s square is on the quilt."
        return Page(line: "Night night, Mac.", second: c.isEmpty ? "Night night, you." : "Night night, \(c).", smallPrint: small)
    }

    static func morning(asleep: Int) -> Page {
        asleep == 0
            ? Page(line: "Good morning!", second: "Everybody’s up already.")
            : Page(line: "Good morning!", second: asleep == 1 ? "One sleepyhead is still in bed." : "\(capital(word(asleep))) sleepyheads are still in bed.",
                   smallPrint: "Press one to wake it, or choose Wake Everybody.")
    }

    static func everybodyTucked(_ n: Int) -> Page {
        Page(line: "Night night, everybody.", second: "\(capital(word(n))) at once. Very efficient.")
    }

    static func everybodyUp(morning: Bool) -> Page {
        morning ? Page(line: "Morning, everybody!", second: "Have a lovely day.") : Page(line: "Everybody’s up again!", second: "Well, that didn’t last.")
    }

    static func rose(name: String, left: Int) -> Page {
        Page(line: "Morning, \(name)!", second: left == 0 ? "That’s everybody. Have a lovely day." : left == 1 ? "One still snoozing." : "\(capital(word(left))) still snoozing.")
    }
}

/// What happens after the lamp goes out.
enum LightsOut: String, CaseIterable, Codable, Sendable {
    case display, mac, nothing
    var title: String {
        switch self {
        case .display: "Put the display to sleep"
        case .mac: "Put the Mac to sleep"
        case .nothing: "Stay on, dimmed"
        }
    }
}

/// What "tucked in" does to the real app.
enum TuckStyle: String, CaseIterable, Codable, Sendable {
    case hide, quit
    var title: String {
        switch self {
        case .hide: "Hide its windows"
        case .quit: "Quit it, politely"
        }
    }
}

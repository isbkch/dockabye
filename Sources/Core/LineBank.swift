import Foundation

/// Hand-written lines, so the book is complete with no model at all.
/// Every line finishes the sentence "You …".
enum LineBank {
    static let byBundle: [String: [String]] = [
        "com.apple.finder": ["put every toy back in its box.", "knew where everything was hiding.", "carried the boxes up and down the stairs."],
        "com.apple.Safari": ["looked out of every window.", "sailed all the way round the world.", "followed the compass home."],
        "com.google.Chrome": ["opened one hundred little doors.", "looked out of every window.", "ran here, there and everywhere."],
        "com.brave.Browser": ["were a very brave lion.", "looked out of every window.", "roared at all the nosy crows."],
        "org.mozilla.firefox": ["curled your tail around the world.", "ran through the woods like a fox."],
        "company.thebrowser.Browser": ["painted a rainbow over the pond.", "looked out of every window."],
        "com.apple.mail": ["posted letters through every door.", "carried the big bag of letters."],
        "com.microsoft.Outlook": ["posted letters through every door.", "remembered everybody’s birthday."],
        "com.tinyspeck.slackmacgap": ["chattered like a tree full of birds.", "knocked on everybody’s door. Knock, knock!"],
        "com.hnc.Discord": ["giggled with all your friends.", "whispered secrets in the den."],
        "com.apple.MobileSMS": ["waved hello to grandma.", "sent blue bubbles up into the sky."],
        "net.whatsapp.WhatsApp": ["rang everybody up to say hello.", "sent kisses across the sea."],
        "com.apple.FaceTime": ["blew kisses to grandma."],
        "us.zoom.xos": ["put all the faces in little boxes.", "waved goodbye eleven times."],
        "com.microsoft.teams2": ["sat everybody in a circle."],
        "com.apple.dt.Xcode": ["built tall towers with your hammer.", "hammered and hammered. Bang, bang, bang!"],
        "com.microsoft.VSCode": ["wrote very long letters to the robots.", "tidied up all the tiny numbers."],
        "com.apple.Terminal": ["told the robot what to do.", "whispered magic words to the robot."],
        "com.googlecode.iterm2": ["whispered magic words to the robot."],
        "com.mitchellh.ghostty": ["said “boo!” and the robot jumped."],
        "com.anthropic.claudefordesktop": ["answered every single “but why?”", "helped and helped and helped."],
        "com.openai.chat": ["answered every single “but why?”"],
        "com.electron.ollama": ["hummed like a big soft llama."],
        "com.spotify.client": ["sang every song you know.", "danced until your socks fell off."],
        "com.apple.Music": ["sang every song you know.", "played the drums on the pots and pans."],
        "com.apple.podcasts": ["listened with your big ears."],
        "com.apple.Photos": ["kept every smile in a box."],
        "com.apple.Notes": ["remembered the milk and the bananas."],
        "com.apple.reminders": ["remembered everybody’s mittens."],
        "com.apple.iCal": ["counted all the days until the party.", "knew exactly when it was snack time."],
        "com.apple.Maps": ["knew the way to grandma’s house."],
        "com.apple.weather": ["told the rain to stop. It didn’t."],
        "com.apple.Preview": ["held the pictures very, very still."],
        "com.apple.TextEdit": ["wrote your name in big round letters."],
        "com.apple.iBooksX": ["read just one more story. And one more."],
        "com.apple.Dictionary": ["learned all the long words. Hippopotamus!"],
        "com.apple.calculator": ["counted all the fingers and the toes."],
        "com.apple.Chess": ["took the little horse for a walk."],
        "com.apple.systempreferences": ["turned all the knobs and dials."],
        "com.apple.ActivityMonitor": ["checked that everyone was breathing."],
        "com.apple.FinalCut": ["snipped the film with tiny scissors."],
        "com.apple.garageband10": ["banged on every drum."],
        "com.apple.logic10": ["banged on every drum."],
        "com.apple.Stickies": ["stuck yellow squares on everything."],
        "com.apple.FontBook": ["lined up all the A’s and B’s and C’s."],
        "com.figma.Desktop": ["coloured in, right up to the lines."],
        "org.blenderfoundation.blender": ["made a doughnut out of nothing."],
        "com.docker.docker": ["stacked the boxes on the whale."],
        "notion.id": ["wrote lists of all the lists."],
        "md.obsidian": ["tied all your thoughts up with string."],
        "com.valvesoftware.steam": ["played outside until it got dark."],
        "com.colliderli.iina": ["watched the duck film again. Again!"],
    ]

    static let byCategory: [(match: String, lines: [String])] = [
        ("games", ["played outside until it got dark.", "won every race but one."]),
        ("developer-tools", ["built a very tall tower.", "fixed the wobbly wheel on the cart.", "taught the robot to say please."]),
        ("music", ["sang every song you know.", "banged on every drum."]),
        ("video", ["put on a puppet show.", "watched the clouds make faces."]),
        ("photography", ["kept every smile in a box."]),
        ("graphics-design", ["painted the whole fence blue.", "coloured in, right up to the lines."]),
        ("social-networking", ["chattered like a tree full of birds.", "said hello to the whole street."]),
        ("finance", ["counted every penny in the piggy bank."]),
        ("business", ["wore your best shoes all day.", "carried the very important papers."]),
        ("education", ["learned a new word. Hippopotamus!"]),
        ("reference", ["looked it up in the big book."]),
        ("books", ["read just one more story. And one more."]),
        ("news", ["told everybody what happened."]),
        ("weather", ["told the rain to stop. It didn’t."]),
        ("travel", ["packed the little suitcase."]),
        ("food", ["stirred the soup all by yourself."]),
        ("healthcare", ["counted everybody’s heartbeats."]),
        ("sports", ["kicked the ball right over the wall."]),
        ("lifestyle", ["watered all the flowers."]),
        ("productivity", ["put everything in a nice straight line.", "ticked off every single thing."]),
        ("utilities", ["tightened all the little screws.", "swept the crumbs from under the table."]),
        ("entertainment", ["put on a puppet show."]),
    ]

    static let anyone = ["helped and helped and helped.", "worked hard all day long.", "jumped in every puddle.",
                         "carried the heavy bucket all by yourself.", "ran up the hill and rolled back down.",
                         "found a very good stick.", "waited very nicely for your turn."]

    static func lines(bundleID: String, category: String?) -> [String] {
        if let l = byBundle[bundleID] { return l }
        if let c = category, let m = byCategory.first(where: { c.contains($0.match) }) { return m.lines }
        return anyone
    }

    /// Stable for one evening, different the next, and different between neighbours.
    static func line(bundleID: String, category: String?, evening: String) -> String {
        let l = lines(bundleID: bundleID, category: category)
        var h: UInt64 = 1_469_598_103_934_665_603
        for b in (bundleID + evening).utf8 { h = (h ^ UInt64(b)) &* 1_099_511_628_211 }
        return l[Int(h % UInt64(l.count))]
    }
}

/// Decides whether something the model wrote is fit for a two-year-old at bedtime.
enum LineCheck {
    static let banned: Set<String> = ["app", "apps", "application", "computer", "computers", "software", "code", "coding", "data", "database",
        "internet", "website", "web", "online", "file", "files", "email", "emails", "browser", "server", "program", "screen", "digital",
        "kill", "killed", "dead", "died", "die", "blood", "gun", "knife", "hurt", "scary", "monster", "monsters", "ghost", "beer", "wine",
        "hate", "stupid", "hell", "god", "sex", "naked", "drug", "drugs", "poison", "fire", "burned", "drowned", "user", "users", "chat", "ai"]
    static let irregular: Set<String> = ["ran", "sang", "built", "made", "kept", "held", "drew", "flew", "found", "gave", "took", "told", "wrote", "read",
        "rode", "swam", "swept", "threw", "caught", "brought", "bought", "dug", "fed", "hid", "knew", "led", "lit", "rang", "said", "sat", "saw",
        "sent", "shook", "slid", "spoke", "spun", "stood", "stuck", "swung", "taught", "thought", "were", "wore", "blew", "drove", "went", "had",
        "put", "cut", "hung", "met", "won", "woke", "sewed", "drank", "ate", "grew", "let", "set", "sold", "felt", "left", "heard", "bent", "wound"]

    static func clean(_ raw: String, appName: String) -> String? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'‘’*_ "))
        if s.contains(where: \.isNewline) { return nil }
        // First sentence only.
        if let end = s.firstIndex(where: { ".!?".contains($0) }) { s = String(s[..<end]) }
        for lead in ["you ", "today you ", "and you "] where s.lowercased().hasPrefix(lead) { s = String(s.dropFirst(lead.count)) }
        s = s.replacingOccurrences(of: "'", with: "’").trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-—"))
        guard let f = s.first, f.isLetter else { return nil }
        s = f.lowercased() + s.dropFirst()
        let words = s.lowercased().split { !($0.isLetter || $0 == "’") }.map(String.init)
        guard (3...10).contains(words.count), s.count <= 58 else { return nil }
        guard words.allSatisfy({ !banned.contains($0) && $0.count <= 12 }) else { return nil }
        for part in appName.lowercased().split(separator: " ") where part.count > 3 && words.contains(String(part)) { return nil }
        guard words[0].hasSuffix("ed") || irregular.contains(words[0]) else { return nil }
        guard s.allSatisfy({ $0.isLetter || " ,’-".contains($0) }) else { return nil }
        return s + "."
    }
}

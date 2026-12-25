import Foundation
import NaturalLanguage

/// Hand-written lines, so the book is complete with no model at all.
/// Every line finishes the sentence "You …".
enum LineBank {
    static let byBundle: [String: [String]] = [
        "com.apple.finder": ["put every toy back in its box.", "knew where everything was hiding.", "carried the boxes up and down the stairs.", "found the other sock."],
        "com.apple.Safari": ["looked out of every window.", "sailed all the way round the world.", "followed the compass home.", "saw an elephant. A real one!"],
        "com.google.Chrome": ["opened one hundred little doors.", "looked out of every window.", "ran here, there and everywhere.", "forgot to shut a single door."],
        "com.brave.Browser": ["were a very brave lion.", "looked out of every window.", "roared at all the nosy crows.", "shooed the pigeons off the path."],
        "org.mozilla.firefox": ["curled your tail around the world.", "ran through the woods like a fox.", "dug a den and went right in."],
        "com.microsoft.edgemac": ["surfed on the very big wave.", "looked out of every window."],
        "company.thebrowser.Browser": ["painted a rainbow over the pond.", "looked out of every window.", "folded all the windows into a boat."],
        "company.thebrowser.dia": ["asked the window a question.", "looked out of every window."],
        "com.apple.mail": ["posted letters through every door.", "carried the big bag of letters.", "licked every single stamp.", "waited for the postman. And waited."],
        "com.microsoft.Outlook": ["posted letters through every door.", "remembered everybody’s birthday.", "carried the big bag of letters."],
        "com.superhuman.electron": ["ran all the way with the letters.", "posted letters through every door."],
        "com.tinyspeck.slackmacgap": ["chattered like a tree full of birds.", "knocked on everybody’s door. Knock, knock!", "clapped for everyone, even the cat.", "said “ding!” forty-three times."],
        "com.hnc.Discord": ["giggled with all your friends.", "whispered secrets in the den.", "talked right through your dinner."],
        "com.apple.MobileSMS": ["waved hello to grandma.", "sent blue bubbles up into the sky.", "sent a heart. And another heart."],
        "net.whatsapp.WhatsApp": ["rang everybody up to say hello.", "sent kisses across the sea.", "told the aunties all about it."],
        "ru.keepcoder.Telegram": ["threw a hundred paper aeroplanes.", "folded a letter so it could fly."],
        "org.whispersystems.signal-desktop": ["kept a secret and never told.", "whispered it, very quietly."],
        "com.apple.FaceTime": ["blew kisses to grandma.", "showed grandpa the ceiling.", "waved with both hands."],
        "us.zoom.xos": ["put all the faces in little boxes.", "waved goodbye eleven times.", "forgot to turn your voice on."],
        "com.microsoft.teams2": ["sat everybody in a circle.", "rang the bell and everybody came.", "waited for one more person."],
        "com.apple.dt.Xcode": ["built tall towers with your hammer.", "hammered and hammered. Bang, bang, bang!", "fixed one thing and broke two.", "built it, and it stayed up!"],
        "com.apple.iphonesimulator": ["pretended to be a telephone.", "played telephones all by yourself."],
        "com.microsoft.VSCode": ["wrote very long letters to the robots.", "tidied up all the tiny numbers.", "mended the robot’s wobbly arm.", "coloured every word a new colour."],
        "com.todesktop.230313mzl4w4u92": ["finished everybody’s sentences.", "taught the robot to tie its shoes.", "built a tower without looking."],
        "dev.zed.Zed": ["ran so fast your hat blew off.", "wrote it down, quick as a rabbit."],
        "com.exafunction.windsurf": ["flew across the water on a sail.", "held on tight when it got windy."],
        "com.jetbrains.intellij": ["put all the pieces in the right order.", "found the one missing piece."],
        "com.apple.Terminal": ["told the robot what to do.", "whispered magic words to the robot.", "sat in the dark and typed. Tap, tap."],
        "com.googlecode.iterm2": ["whispered magic words to the robot.", "told the robot what to do.", "split in two. And then in four."],
        "com.mitchellh.ghostty": ["said “boo!” and the robot jumped.", "whispered magic words to the robot.", "floated about in a white sheet."],
        "dev.warp.Warp-Stable": ["went to the moon and back by lunch.", "told the robot what to do."],
        "com.anthropic.claudefordesktop": ["answered every single “but why?”", "helped and helped and helped.", "thought about it very, very hard.", "said “good question!” all day."],
        "com.openai.chat": ["answered every single “but why?”", "told a story about a talking whale.", "knew an awful lot about dinosaurs."],
        "com.openai.codex": ["did all the fiddly bits.", "fixed the train while we had lunch."],
        "com.electron.ollama": ["hummed like a big soft llama.", "ate hay and thought about words."],
        "ai.elementlabs.lmstudio": ["squeezed a giant into a little house.", "got ever so warm from thinking."],
        "com.t3tools.t3code": ["bossed the robots about all day.", "told three robots to take turns."],
        "com.linear": ["walked in a perfectly straight line.", "ticked off every single thing."],
        "com.spotify.client": ["sang every song you know.", "danced until your socks fell off.", "sang the same song nine times."],
        "com.apple.Music": ["sang every song you know.", "played the drums on the pots and pans.", "hummed all the way home."],
        "com.apple.podcasts": ["listened with your big ears.", "heard a very long story about bees."],
        "com.apple.TV": ["watched the duck film again. Again!", "ate popcorn in the dark."],
        "com.apple.Photos": ["kept every smile in a box.", "said “cheese!” to the whole family.", "found the one with the paddling pool."],
        "com.apple.PhotoBooth": ["pulled your very silliest face.", "stretched your nose down to your toes."],
        "com.apple.Notes": ["remembered the milk and the bananas.", "wrote it down before it flew away.", "drew a cat. Maybe a dog."],
        "com.apple.freeform": ["drew on the biggest paper there is.", "drew right off the edge of the page."],
        "com.apple.reminders": ["remembered everybody’s mittens.", "said “don’t forget!” and didn’t."],
        "com.apple.iCal": ["counted all the days until the party.", "knew exactly when it was snack time.", "found a day with nothing in it."],
        "com.apple.AddressBook": ["knew every single person’s name.", "waved at everyone on the street."],
        "com.apple.Maps": ["knew the way to grandma’s house.", "went the long way, past the cows.", "said “turn left” and we turned left."],
        "com.apple.findmy": ["found the keys. They were in your hand.", "won every game of hide and seek."],
        "com.apple.weather": ["told the rain to stop. It didn’t.", "looked up and saw a sheep-shaped cloud.", "brought an umbrella, just in case."],
        "com.apple.stocks": ["went up the hill. And down the hill.", "slid all the way down the slide."],
        "com.apple.news": ["told everybody what happened.", "read the paper with your legs crossed."],
        "com.apple.Home": ["turned the lights on. Off. On. Off.", "checked that the door was shut."],
        "com.apple.VoiceMemos": ["sang into a hairbrush.", "listened to yourself being a cow."],
        "com.apple.AppStore": ["looked in every shop window.", "carried the shopping all the way home."],
        "com.apple.Preview": ["held the pictures very, very still.", "looked at everything through a magnifying glass."],
        "com.apple.TextEdit": ["wrote your name in big round letters.", "wrote one word and rubbed it out."],
        "com.apple.iBooksX": ["read just one more story. And one more.", "read under the table with a torch."],
        "com.apple.Dictionary": ["learned all the long words. Hippopotamus!", "knew the word for the end of a shoelace."],
        "com.apple.calculator": ["counted all the fingers and the toes.", "shared the biscuits out fairly.", "counted the stairs. There were twelve."],
        "com.apple.Chess": ["took the little horse for a walk.", "let the queen win again.", "lost a castle down the sofa."],
        "com.apple.systempreferences": ["turned all the knobs and dials.", "turned it off and on again."],
        "com.apple.ActivityMonitor": ["checked that everyone was breathing.", "told somebody to stop eating so fast."],
        "com.apple.Console": ["wrote down everything everyone said."],
        "com.apple.shortcuts": ["found a hole in the hedge.", "went the quick way, under the fence."],
        "com.apple.Passwords": ["looked after everybody’s keys.", "kept a secret and never told."],
        "com.1password.1password": ["looked after everybody’s keys.", "kept a secret and never told."],
        "com.apple.ScreenContinuity": ["held the telephone up very high."],
        "com.apple.QuickTimePlayerX": ["watched the birthday film again.", "pressed play. And pause. And play."],
        "com.apple.FinalCut": ["snipped the film with tiny scissors.", "cut out the bit where it rained."],
        "com.adobe.PremierePro": ["snipped the film with tiny scissors."],
        "com.blackmagic-design.DaVinciResolve": ["painted the whole film gold.", "snipped the film with tiny scissors."],
        "com.apple.garageband10": ["banged on every drum.", "started a band with the cat."],
        "com.apple.logic10": ["banged on every drum.", "played the piano with your elbows."],
        "com.ableton.live": ["banged on every drum.", "made the floor go boom, boom, boom."],
        "com.apple.Stickies": ["stuck yellow squares on everything."],
        "com.apple.FontBook": ["lined up all the A’s and B’s and C’s.", "dressed the letters in fancy hats.", "taught the Q to curl its tail."],
        "com.apple.DigitalColorMeter": ["found the exact blue of the sky.", "asked every flower what colour it was."],
        "com.apple.ScreenSharing": ["peeked in at somebody else’s window."],
        "com.apple.iWork.Pages": ["wrote a whole page without a blot."],
        "com.apple.iWork.Numbers": ["put the counting beads in rows."],
        "com.apple.iWork.Keynote": ["stood on a box and told everybody."],
        "com.apple.Pages": ["wrote a whole page without a blot."],
        "com.apple.Numbers": ["put the counting beads in rows."],
        "com.apple.Keynote": ["stood on a box and told everybody."],
        "com.microsoft.Word": ["wrote a whole page without a blot.", "used up all the ink."],
        "com.microsoft.Excel": ["put the counting beads in rows.", "added it up twice to be sure."],
        "com.microsoft.Powerpoint": ["stood on a box and told everybody.", "pointed at things with a long stick."],
        "com.figma.Desktop": ["coloured in, right up to the lines.", "moved it one tiny step to the left.", "drew a square. A very good square."],
        "com.adobe.Photoshop": ["painted the grass a bit more green.", "gave the horse an extra leg."],
        "com.adobe.LightroomClassicCC7": ["polished the sunshine."],
        "com.adobe.illustrator": ["bent a line until it was a bird."],
        "com.bohemiancoding.sketch3": ["drew a yellow diamond in the sand."],
        "org.blenderfoundation.blender": ["made a doughnut out of nothing.", "squashed a ball of clay into a dragon."],
        "com.docker.docker": ["stacked the boxes on the whale.", "rode on the whale’s back."],
        "notion.id": ["wrote lists of all the lists.", "put a little picture on every page."],
        "md.obsidian": ["tied all your thoughts up with string.", "found a shiny black stone."],
        "com.culturedcode.ThingsMac": ["ticked off every single thing.", "put a neat blue tick in the box."],
        "com.valvesoftware.steam": ["played outside until it got dark.", "said “just one more go.”"],
        "com.colliderli.iina": ["watched the duck film again. Again!", "ate popcorn in the dark."],
        "org.videolan.vlc": ["wore a traffic cone as a hat.", "watched the duck film again. Again!"],
        "com.readdle.PDFExpert-Mac": ["ran a yellow crayon under the good bits."],
    ]

    /// Written by hand for this very app, so nobody needs to make one up.
    static func knows(_ bundleID: String) -> Bool { byBundle[bundleID] != nil }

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
        // Neighbours start at different places; then everyone moves on by one line a night.
        var h: UInt64 = 1_469_598_103_934_665_603
        for b in bundleID.utf8 { h = (h ^ UInt64(b)) &* 1_099_511_628_211 }
        let p = evening.split(separator: "-").compactMap { Int($0) }
        let day = p.count == 3 ? Calendar(identifier: .gregorian).date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)).map { Int($0.timeIntervalSince1970 / 86_400) } ?? 0 : 0
        return l[(Int(h % 1_000) + max(0, day)) % l.count]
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
        guard soundsWhole(s) else { return nil }
        return s + "."
    }

    /// Small models drop their articles: "lifted big rock over shoulder". A picture book never does.
    static func soundsWhole(_ s: String) -> Bool {
        let text = "You " + s + "."
        let t = NLTagger(tagSchemes: [.lexicalClass])
        t.string = text
        t.setLanguage(.english, range: text.startIndex..<text.endIndex)
        var words: [(String, NLTag?)] = []
        t.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .lexicalClass, options: [.omitWhitespace, .omitPunctuation]) { tag, r in
            words.append((text[r].lowercased(), tag))
            return true
        }
        let small: Set<String> = ["a", "an", "the", "your", "my", "his", "her", "their", "our", "its", "every", "each", "no", "one", "some", "any", "all", "another", "this", "that", "much", "more"]
        for (i, w) in words.enumerated() where w.1 == .noun && !w.0.hasSuffix("s") && i > 0 {
            if i + 1 < words.count, words[i + 1].1 == .noun { continue }          // first half of a pair
            var j = i - 1
            while j > 0, words[j].1 == .adjective || words[j].1 == .noun || words[j].0.hasSuffix("’s") { if words[j].0.hasSuffix("’s") { break }; j -= 1 }
            if small.contains(words[j].0) || words[j].0.hasSuffix("’s") || words[j].1 == .number || words[j].1 == .determiner { continue }
            if uncountable.contains(w.0), words[i - 1].1 != .adjective { continue }
            return false
        }
        return true
    }
    private static let uncountable: Set<String> = ["water", "sand", "mud", "soup", "snow", "rain", "music", "paint", "milk", "honey", "bread", "string", "home", "work", "grass", "air",
        "town", "paper", "time", "clay", "glue", "jam", "tea", "sunshine", "everybody", "everyone", "somebody", "everything", "something", "breakfast", "lunch", "dinner", "tag", "hide", "wool", "butter"]
}

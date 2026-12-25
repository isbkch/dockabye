// Riskiest part 2: is the on-device model good enough to say what an app does, to a two-year-old?
import FoundationModels
import Foundation
@Generable struct Line { @Guide(description:"What this app did all day, told to a two-year-old. Starts with a past-tense verb. Four to nine short everyday words. A concrete picture, no computer words.") var did: String }
let apps=[("Safari","web browser"),("Xcode","developer tools"),("Slack","team chat"),("Terminal","command line"),("Figma","design"),("Spotify","music"),("Mail","email"),("Google Chrome","web browser"),("Docker Desktop","containers"),("TablePlus","database client"),("Blender","3D graphics"),("Zoom","video calls"),("Claude","AI assistant"),("Calendar","calendar"),("Finder","files"),("Final Cut Pro","video editing")]
let t=Date()
for (n,c) in apps {
 let s=LanguageModelSession(instructions:"""
 You write one line of a bedtime picture book for a two-year-old. The characters are the apps on a computer, and tonight each one goes to bed. Say what the app did today as a small, warm, physical picture a toddler can see: animals, blocks, doors, boxes, letters, songs, mud, buckets. Never use computer words, brand names or the app's name. Never use the word 'app'.
 Examples: Photos -> kept every smile in a box. Maps -> knew the way to grandma's house. Notes -> remembered the milk and the bananas. Preview -> held the pictures very, very still.
 """)
 do{ let r=try await s.respond(to:"The app is \(n) (\(c)).",generating:Line.self,options:GenerationOptions(temperature:0.8)); print("\(n): You \(r.content.did)") }catch{print(n,"ERR",error)}
}
print("total",-t.timeIntervalSinceNow)

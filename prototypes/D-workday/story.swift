// Riskiest part: can the on-device model turn a real commit log into a page a toddler wants to hear?
import FoundationModels
import Foundation
@Generable struct Book { @Guide(description:"Title of the picture book") var title:String; @Guide(description:"Five pages, each one short sentence for a two-year-old",.count(5)) var pages:[String] }
let log="""
fix: race condition in payment retry queue
feat: add dark mode to dashboard
chore: bump postgres to 17
fix: null pointer when user has no avatar
revert "feat: new onboarding"
"""
let t=Date()
for _ in 0..<2 {
 let s=LanguageModelSession(instructions:"Turn a grown-up's day at work into a five-page picture book for their two-year-old. Each page is about one real thing they did, as a physical picture. No computer words.")
 let r=try await s.respond(to:"Today at work:\n\(log)",generating:Book.self); print(r.content.title); r.content.pages.forEach{print("  -",$0)}
}
print("total",-t.timeIntervalSinceNow)

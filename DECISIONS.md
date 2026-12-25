# Decisions

1. **No approval gates.** The brief says nobody will answer, so I decide and log here.
2. **Idea: Dockabye.** Reasons in UNIQUENESS.md.
3. **"Asleep" means hidden by default, not quit.** Hiding is instant, reversible and cannot lose work. Quitting politely is an option for the grown-up; it never force-quits, and an app that refuses is shown as still awake.
4. **Not SIGSTOP.** Really freezing the processes would be the purest joke, but if Dockabye crashed the user would wake up to frozen apps.
5. **Finder is only ever hidden.** Quitting it is hostile and it relaunches anyway.
6. **The child's line may be invented, the grown-up's line may not.** Facts never pass through the language model.
7. **macOS 26+.** Needed for Foundation Models. The app is complete without the model: there is a hand-written line for common apps and categories.
8. **No sandbox.** Hiding and quitting other apps is not possible from the sandbox.
9. **Testing on somebody's real Mac.** Test runs use a debug-only allow-list so they only ever touch apps I launched. Release builds contain neither the allow-list nor the driver.
10. **AppKit owns the app, menus and windows; SwiftUI draws the words, letter, quilt and settings; Metal draws the room.** SwiftUI's command menus went stale and left Undo dead, so the menu bar is hand-built and validated when used.
11. **The model only writes for apps the hand-written bank doesn't know.** Its lines were worse than the hand-written ones for known apps. Every line it writes passes checks, or a plain line for that kind of app is used.
12. **No AppKit window restoration.** After a crash it blocks launch with a question. Dockabye remembers its own evening instead.
13. **Closing the last window quits.** It is one room. The evening is saved, so tomorrow's morning still works.
14. **The icon's nightcap is navy, not red.** Red with white fur said Santa.
15. **My test driver never confirms a save panel.** Once it did, by accident; it reported a path in Documents, and I checked that nothing had been written there. The command was removed.
16. **Little Hands is offered on the letter.** It is the mode a toddler needs, and a menu is where a toddler's parent won't look.
17. **The square is the reward, and it shows up by itself.** It is pinned to the wall when the lamp goes out. No streaks: a missed night leaves no gap and nobody is told off.
18. **Is it remarkable?** I think so, for the first minute and the first week. Seeing your own Dock in pyjamas is funny at once, and tucking them in really does something. I am less sure about month three; the quilt, the true small print and whatever is open that night have to carry it. No redesign: the idea is strong and the weak spot can only be judged by a family using it.

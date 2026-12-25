# Uniqueness

**The idea.** Dockabye puts your Mac to bed. The apps that are really running lie in one long bed under a quilt; your toddler tucks them in one at a time, each one really goes away, and when the last is asleep the Mac goes dark.

**Verdict: no equivalent found.** That is a statement about the searches below, not proof that none exists. Pieces of it exist separately (see "Closest things"); nothing found puts the *actual running apps* to bed as characters.

## How I searched (2026-12-25)
Web search, plus the iTunes Search API (Mac and iOS stores), Hacker News (Algolia) and GitHub repository search, with extra web searches restricted to `apps.apple.com`, `producthunt.com`, `github.com` and `setapp.com`. Reddit was only covered through general web search. The iTunes API began refusing requests part-way through (HTTP 403), so for ideas D, E and F the Mac App Store evidence comes mostly from web search and is thinner. GitHub search needs every word to match, so "none" from long queries there is weak evidence.

### A. Goodnight, everything that is open (chosen)
Queries: *goodnight mac · bedtime story quit apps · put apps to sleep bedtime kids · say goodnight to your computer · tuck in computer bedtime · quit all apps end of day ritual · shutdown ritual end workday mac · goodnight moon parody apps · personalized bedtime book running apps · Mac app that says goodnight to each open app and quits them · goodnight bedtime routine app for your computer children's book style · bedtime story generated from your open apps or browser tabs · end of workday shutdown ritual restores next morning Product Hunt · toddler say goodnight to laptop ritual (reddit) · "Goodnight Moon" style "goodnight Slack" · Setapp wind down quit all apps · github "good night" quit running apps with animation · "Goodnight Mac/Macintosh/Laptop" · Mac Dock icons with faces sleeping in bed · "goodnight apps" tuck in icons · "Nighty Night" turn off lights · "put your Mac to bed" characters · macapps whimsical characters kids tuck in · "Dockabye"*

| Closest thing | What it is | What Dockabye does that it doesn't |
|---|---|---|
| [Nighty Night!](https://apps.apple.com/us/app/nighty-night/id428492588) (Fox & Sheep) | The nearest cousin in *feeling*: toddlers switch off lights and put farm animals to bed | Fictional, identical every night, changes nothing. Dockabye's cast is whatever is open tonight, and tucking in has a real effect |
| [Tap to Sleep](https://apps.apple.com/us/app/-/id6470200980) | "Goodnight Zoo": settle animals one by one | Same as above |
| [Quit All Apps](https://apps.apple.com/app/quit-all-apps/id6752781428), [MacQuit](https://www.producthunt.com/products/macquit), [Bye](https://github.com/designsbymuzeer/Bye-Mac-App) | One click quits everything | The practical effect overlaps; the experience (a shared bedtime ritual) does not. They are utilities for one adult |
| [Sleepr](https://sleepr.app/), [Sleepy](https://apps.apple.com/us/app/sleepy/id423850191?mt=12), [Acostarse](https://www.starlightapps.org/post/introducing-acostarse-a-bedtime-reminder-app-for-mac) | Sleep timers and bedtime reminders | No cast, no child, no apps being put away |
| [goodnight](https://github.com/sambatia/goodnight) | Terminal word that sleeps the Mac when coding agents finish | Shares a word and a joke, not an experience |
| [BlinkBuddy / Googly Eyes](https://www.macstories.net/roundups/whimsy-roundup-six-playful-apps-and-customizations-for-your-mac/) | Eyes in the Dock or menu bar | Decoration on one icon; no bed, no ritual |
| [*Goodnight iPad*](https://www.penguinrandomhouse.com/books/310566/goodnight-ipad-by-ann-droyd/), [*Goodnight Server Room*](https://www.lulu.com/shop/td-smith-and-emily-krueger/goodnight-server-room/paperback/product-wmenv5.html) | Printed parodies | Proof that parents find the joke funny. A book cannot know what is open on your Mac |

The name "Dockabye" returned no product.

### B. A garbage truck that empties the Trash (dropped: already exists)
Queries: *garbage truck trash · garbage truck empty trash mac · trash day desktop animation · oscar the grouch trash mac · garbage truck kids · empty trash animation toddler · dump truck desktop files · fun way to empty trash macos · Mac app garbage truck animation empties the Trash kids*
[Garbage Truck](https://mac.softpedia.com/get/Utilities/Garbage-Truck.shtml) already empties the Trash on a schedule with truck sounds and a flashing truck; [The Grouch](https://macintoshrepository.org/200-the-grouch) did Oscar in the Trash on classic Mac OS; [Bananabin](https://www.creativebloq.com/news/bananabin-mac) does flies. Same core experience, so out. It also needs Full Disk Access and permanently deletes files.

### C. Trackpad handprint, true size, every month (runner-up)
Queries: *trackpad handprint · baby handprint growth · multitouch trackpad hand size · kids handprint keepsake · trackpad visualizer fingers · true size baby hand tracker · hand measurement touchpad · finger paint trackpad · MacBook trackpad baby handprint app · kid hand on trackpad github*
No equivalent found. Nearest: [TrackWeight](https://www.tomshardware.com/laptops/macbooks/macbook-pro-trackpad-can-double-as-a-weighing-scale-and-the-source-code-is-free-creator-hacks-trackpad-to-weigh-items-claims-force-touch-system-pretty-accurate) and [TrackpadOSC](https://github.com/LingDong-/TrackpadOSC), which prove the sensor data is there.

### D. "What did you do at work today?" from real commits (runner-up)
Queries: *git commits bedtime story · explain my job to my kid · what did you do at work today kids story · workday recap children's book · commit history story generator · picture book from your work day · daily work summary for kids · parent job storytelling app · app reads your computer activity and explains your job to your child*
No children's version found, but commits-to-story is a crowded shelf ([GitNarrative](https://dev.to/grudged/i-built-gitnarrative-turn-your-git-commits-into-stories-ka0), [gitlore](https://github.com/carlgra/gitlore), [GitStory](https://devpost.com/software/gitstory)). A new prompt on an old idea.

### E. The toddler's own USB keyboard (dropped)
Queries: *toddler keyboard second keyboard · baby keyboard lock work · separate keyboard per window mac · multiple keyboards multi seat macos · kid pretend office computer · baby typing while parent works · toddler fake computer job simulator · exclusive hid keyboard capture mac · second keyboard for baby pretend work mode*
[Toddler Mode](https://github.com/js1664/Toddler-Mode-for-Mac) already ships a pretend Mac and [KeySplash](https://github.com/beautyfree/keysplash) a play overlay. Routing a second keyboard would be new, but needs Input Monitoring and could not be tested without a person and a spare keyboard.

### F. Reverse baby monitor (dropped)
Queries: *quiet while baby sleeps noise meter · typing too loud · shush noise alert · nap time noise monitor mac · keyboard loudness meter · don't wake the baby · quiet mode parent noise warning · baby sleeping quiet mac · reverse baby monitor*
[Shush](https://apps.apple.com/us/app/-/id6757671453) already warns above a loudness limit. Pointing it at a parent is a joke on a meter, and it needs the microphone.

## Prototypes, and why A won
Code is in `prototypes/`; all three were run.

| | Riskiest part | Result | Core interaction | Verdict |
|---|---|---|---|---|
| **A** bed | Facts, hide and quit with no permissions; can the on-device model describe an app to a two-year-old? | 39 ms for all facts; hide / unhide / quit work with no prompt; "Mail: passed letters through a hole", "TablePlus: carried little jars full of seeds" | Real icons with faces under a simulated quilt; one press tucks one in | Funny in one second, different every night, ends itself |
| **C** handprint | Does the trackpad report real millimetres? | Yes, a 156 × 96 mm surface | Stamped prints side by side | Moving, but a once-a-month app, and untestable without a child's hand |
| **D** workday | Model quality on a real commit log | "We took the old toy back and played with a new one". Generic; the true day evaporates | Turning pages | A slide deck with a nice prompt |

A is the only one that is a joke for the parent, a job for the toddler and a real effect on the Mac at the same time, with no permission dialog between opening it and the good part.

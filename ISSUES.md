# Issues

Every problem found while testing the running app, and what happened to it.
"Seen" means I looked at the fixed result in the running app or in a test, not only in the code.

## While building the first complete version

| # | Found | Fixed | Seen |
|---|---|---|---|
| 1 | Nightcap stripes jagged, fluff looked like square pixels | Curve search now bisects; fluff uses turned noise layers | yes |
| 2 | Closed eyes disappeared on grey icons, lashes in two colours | Lids take the icon's overall colour, one lash colour chosen for contrast | yes |
| 3 | Slack quilt bunched into spiky creases while everyone was awake | 62 % of the slack slides down behind the footboard | yes |
| 4 | Linen near the lamp clipped to lemon yellow | Soft shoulder on brightness that keeps the hue | yes |
| 5 | Nothing pointed at the lamp once everyone slept | The page turns to the lamp after three seconds and the chain gives a tug | yes |
| 6 | On-device model lines worse than the hand-written ones | Hand-written bank grew to about 200 lines for 100 apps; the model only writes for apps the bank doesn't know | yes |
| 7 | Quilt window: flat colour, scrolled content under the title, "tonight" shown after tonight was sewn | Real cloth drawing, a hanging rail, "tomorrow" | yes |
| 8 | SwiftUI command menus went stale: Undo and Wake Everybody did nothing | Menu bar rebuilt in AppKit, validated at the moment of use | yes |
| 9 | Morning button covered the last sleeper's nightcap | Moved under the words | yes |
| 10 | **Crash** with nobody in bed (index out of range) | The empty bed is now a made bed | yes |
| 11 | After a crash AppKit blocked the launch with a "reopen windows?" question | Opted out of AppKit window restoration; the app keeps its own state | yes |
| 12 | Pyjama hems stuck out under bunk beds; one-app text squeezed; stars in clumps, or hidden behind the window frame or moon | Geometry fixed, even star spread | yes |
| 13 | 426 MB of memory | Smoothing target is memoryless now: about 330 MB at the default window size, of which about 200 MB is a fixed graphics driver cost | yes |
| 14 | A change of mind while an app was still answering was ignored | Remembered and carried out when the app answers | test |
| 15 | Undo of "Tuck In Everybody" fell apart into single steps, and got renamed | One action, keeps its name | test |

## Round 1

| # | Found | Fixed | Seen |
|---|---|---|---|
| 16 | Model wrote "lifted big rock over shoulder" | Grammar check for missing articles, clearer instructions, falls back to a hand-written line | test |
| 17 | Apps that were quit lost their place in bed after a relaunch | Place is remembered | test |
| 18 | "There were four in the bed" with a fifth asleep in it | "There were five in the bed, and four of them said…" | yes |
| 19 | Damaged quilt file: raw path on screen, no way forward | Show in Finder, or Start a New Quilt, which sets the damaged file aside and never deletes it | yes, test |
| 20 | Save panel floated free instead of belonging to its window | Now a sheet | yes |

Checked and fine in round 1: quitting and reopening real apps, a real app that refuses to quit, an app that dies in bed,
an app that joins, relaunch with apps quit, name field limit, Tab, arrows, Space, Return, Escape, right-click menu, staying up late,
dragging the quilt both ways, saving to a folder without permission, cancelling the save panel, damaged quilt, settings and lines files.

One crash happened in the *test driver* when it confirmed the save panel from code. The app's own save code is tested with a direct path;
pressing Save by hand is listed in NEEDS_HUMAN.md.

## Round 2

Designer's look at 1600 px, the weakest details first:

| # | Found | Fixed | Seen |
|---|---|---|---|
| 21 | Nightcap stripes ran straight across the fold and read as a bathing cap | They fan out from the fold and run down the tail | yes |
| 22 | Left bedpost ball cut flat; window sill touching the right one | More room round the headboard; window moved up | yes |
| 23 | Moon a flat white disc in dark mode | Exposure lowered, craters visible | yes |
| 24 | Smeared noise on the sheet behind the sleepers | Creases softened | yes |
| 25 | Pale wedge between pyjama sleeve and body | Arms blend less into the body | yes |
| 26 | House on the hill was a blob | Drawn again, with a chimney | yes |
| 27 | Tonight's square was only mentioned in small print | It is pinned up beside the window when the lamp goes out, and opens the quilt | yes |
| 28 | Little Hands, the mode a toddler needs, was hidden in a menu | Offered on the letter and in Settings | yes |
| 29 | Old and new words cross-faded on top of each other | One page leaves before the next arrives | yes, frame by frame |
| 30 | **Wrong words**: "Nobody's in bed" over a bed full of sleepers when every app was hidden before the letter closed | The first page looks at who is really there; same for a bed where everybody stays up late | yes, test |

Checked and fine in round 2: Reduce Motion, two-finger swipe both ways, rapid clicking (real hidden state matched the bed),
400 nights on the quilt (about 2.5 % CPU when open), 60 apps in four bunks, unpicking a square and undoing it, Little Hands from the letter and out again,
the damaged quilt banner, the stay-up list in Settings, 342 random actions in 48 seconds with memory flat at about 290 MB and no crash.

## Round 3

Full evening and morning with five real apps, compared with the Mac's own hidden/shown state at each step: all matched.

| # | Found | Fixed | Seen |
|---|---|---|---|
| 31 | "Wake Everybody" button ran into the left bedpost | Moved up, with room round it | yes |
| 32 | Morning headline smaller than every other page | Keeps its size | round 4 |
| 33 | Gill Sans swallowed the space in "Night night, Ada" and before opening quotes | Hair space before those letters | round 4 |
| 34 | Two orphan words under the letter's instructions | Shorter instructions | round 4 |

Waking and lamp-off animations checked frame by frame at a fifth and an eighth of the speed: no pops or crossings.

## Round 4

| # | Found | Fixed | Seen |
|---|---|---|---|
| 35 | About box showed a blank placeholder icon when started outside Finder | It asks for the app's own icon | round 5 |

Checked and fine in round 4: quit mode with a real app (process gone, back after Undo), CPU open 1.5 to 3.3 % and minimised 1 %, closing windows with ⌘W,
closing the last window quits, no errors or faults from the app in the system log, the quilt window light and dark, a 1728 pt wide window,
Release build started from Finder: right icon, real apps in bed, nothing tucked in before the letter is answered. Fixes 32, 33 and 34 seen.

## Round 5

Whole evening by menus and keyboard only, apps that refuse, save panel, frame times while dragging (median 8.3 ms, p95 10.1 ms, worst 17.9 ms).

| # | Found | Fixed | Seen |
|---|---|---|---|
| 36 | An app that keeps refusing left the child stuck, with no way forward on screen | The small print offers "right-click to let it stay up late" | yes |
| 37 | Keyboard focus ring stayed lit after the lamp went out | Goes out with the lamp | yes |
| 38 | About icon still a placeholder after every rebuild (system icon cache) | Loaded from the app itself | yes |

## Round 6

Full sweep again: five real apps through evening, lamp, morning; 13 apps in bunks; the letter reopened from Help; 198 very fast actions; 41 unit tests.

| # | Found | Fixed | Seen |
|---|---|---|---|
| 39 | The kerning fix from round 3 left a double-wide gap in bold headlines ("Night night,  Automator") | Measured the font: the semibold hardly kerns and has no hair space, so only the regular weight gets one | yes |

## Round 7

Full sweep on the final code: letter with a name, click, drag, Tab and Space, undo, redo, staying up late, everybody, lamp, "would sleep the display now",
quit and relaunch into the morning, waking one, the Wake Everybody button, quilt, settings, 24 apps in bunks, the smallest window, lullaby on and off.
The hidden state of the five real apps matched the bed at every check. No functional bugs, no visual flaws worth the name, no crash reports.
One false alarm: ⇧⌘Z seemed dead. The test driver's hand-made event carried the wrong letters; an event built from the keyboard layout, which is what a
real key press gives, fires Redo in the running app. The item is now spelled the way Apple's own menus spell it, which also accepts sloppier events.

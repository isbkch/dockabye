# Needs a human

Nobody was at the Mac during the build, so these were not checked by a person. Each one takes a minute.

| What | Why it was not tested | How far it was tested | What to do |
|---|---|---|---|
| **The display (or the Mac) really going to sleep** | It could have locked the screen and ended the unattended run | Up to the last step: the app logged "would run `pmset displaysleepnow`" (debug switch). The Release build runs it for real | Tuck everybody in, turn off the lamp, wait eight seconds |
| **Waking up the next morning** | Same reason | Morning was tested by moving the saved time back nine hours and relaunching, and by unit tests | Leave Dockabye open overnight; the bed should say "Good morning!" |
| **Pressing Save in the save panel** | Where to save is your choice, so my test never confirms the panel | Panel opens as a sheet and cancels; the picture itself was written to a test folder; no-permission folder gives a message | Window > The Quilt > Save as Picture… |
| **Sound by ear** | No ears | Unit tests check the notes, that each app tucked in takes a voice away, and that lamp off ends in silence | Listen to one bedtime. Volume is in Settings |
| **Trackpad feel** | Events were posted by a test driver, not fingers | Click, drag, two-finger swipe and right-click logic all ran; haptic clicks were never felt | Drag the quilt up slowly, then flick it |
| **Little Hands against real mashing** | ⌘Tab, the power button and Mission Control cannot be posted from inside an app | Full screen, all ordinary keys, ⌘Q and ⌘W caught; hold Escape gets out | Let a toddler loose, then try ⌘Tab |
| **VoiceOver** | Cannot be heard | Every sleeper and the lamp have a label, value, press action and a "stay up late" action; page turns are announced | ⌘F5, then arrow through the bed |
| **Two displays** | One display here | Nothing beyond normal window handling | Drag the window across, try Little Hands on each |
| **Other people's Macs** | Signed only for local use (ad hoc), Apple silicon, macOS 26 or later | Runs here on macOS 27.3.1 | Sign with a Developer ID and notarize before giving it to anyone |

No permission dialog ever appeared. Dockabye asks for none.

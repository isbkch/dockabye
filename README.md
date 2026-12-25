<img src="docs/screenshots/icon.png" width="128" alt="Dockabye icon: a sleepy face in a striped nightcap">

# Dockabye

**The apps that are open on your Mac lie in one long bed in striped pyjamas, and your toddler tucks them in one by one until the Mac goes to sleep.**

![Half the bed asleep](docs/screenshots/3-half-asleep.png)

## Download

Get **Dockabye.zip** from the [latest release](https://github.com/isbkch/dockabye/releases/latest), unzip it and move Dockabye to Applications. It needs an Apple silicon Mac with macOS 26 or later.

The app is not notarized by Apple, so macOS blocks it the first time. Try to open it once, then go to System Settings > Privacy & Security and choose **Open Anyway**. If you'd rather not, [build it yourself](#building-it).

## Using it

1. Open Dockabye. The letter on the wall asks who's helping. Press **Start Bedtime**.
2. Tuck somebody in: press a face, pull the quilt up over it, or bang any key. The real app hides.
3. When everybody's asleep, turn off the lamp. Eight seconds later the display sleeps. Escape stops it.
4. In the morning, press one to wake it, or **Wake Everybody**.

Every night sews one square into a quilt, in the colours of the apps that were open. Find it under Window > The Quilt.

- **Very small hands?** Little Hands (⌘K) fills the screen and turns every key into tucking in. Hold Escape to get out.
- **Work in the background?** Right-click an app and let it stay up late. It is left alone every night.
- **Changed your mind?** Press the face again, pull the quilt down, or ⌘Z.
- **Rather quit apps than hide them?** Choose it on the letter or in Settings. They are asked politely, never forced, and are opened again in the morning.

Everything stays on the Mac: no account, no network, no permission dialogs. Files are in `~/Library/Application Support/Dockabye`.

## Pictures

All of the real, running app, showing system apps opened for the test. The quilt was filled with made-up nights to show what a month and a half looks like.

| | |
|---|---|
| ![Letter](docs/screenshots/1-letter.png) First launch | ![Wide awake](docs/screenshots/2-wide-awake.png) Early evening (light appearance) |
| ![Staying up late](docs/screenshots/4-staying-up-late.png) Staying up late, with a torch | ![Lights out](docs/screenshots/5-lights-out.png) Lights out, tonight's square on the wall |
| ![Morning](docs/screenshots/6-morning.png) Morning | ![Bunk beds](docs/screenshots/9-bunk-beds.png) 24 apps need bunk beds |
| ![Quilt](docs/screenshots/7-quilt.png) The quilt | ![Settings](docs/screenshots/8-settings.png) Settings |

## Building it

Needs an Apple silicon Mac with macOS 26 or later and Xcode 26 or later (only Xcode 27 was tried).

```sh
scripts/build.sh          # makes build/Dockabye.app
scripts/test.sh           # 41 unit tests; never touches running apps
```

Or open `Dockabye.xcodeproj` and press Run. The project file is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen); you only need that if you add files.

**Careful with Run:** it uses your real apps. Debug builds accept `DOCKABYE_CROWD=5` (a pretend bed) and `DOCKABYE_NO_SLEEP=1` in the scheme's environment.

## What's good, what isn't

**Good**
- The joke lands at once, because it is your own Dock in the bed.
- It does something real, and all of it can be undone.
- The quilt is simulated cloth: it can be caught halfway, and it folds round whoever is awake.
- The small print for the grown-up is always true ("Up for three days, fourteen windows open, 2.9 GB for dinner").
- It ends. Nothing autoplays.

**Not so good**
- No child has tried it. The timing, the words and Little Hands are my best guess.
- With one or two apps open, bedtime is over in seconds. With 60, faces are small.
- About 100 apps have hand-written lines. Others get one from the model built into macOS, which is sometimes a bit flat.
- English only, and the nursery rhyme won't translate easily.
- It uses about 300 MB of memory with the window open, mostly graphics.
- Menu bar apps without a Dock icon are not in the bed.
- Little Hands cannot block the power button.

## Not checked by a person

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

## More

[Design brief](DESIGN_BRIEF.md) · [Why it's new](UNIQUENESS.md) · [Decisions](DECISIONS.md) · [Issues found and fixed](ISSUES.md) · [40 ideas](docs/IDEAS.md) · [Progress](PROGRESS.md)

## License

[MIT](LICENSE)

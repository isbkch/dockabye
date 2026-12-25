# PROGRESS

Read this first after any restart. Newest status at the top of "Status".

## Preflight (2026-12-25)

| Check | Result | Workaround |
|---|---|---|
| Xcode / CLT | Xcode 27.0 (27A266a), Swift 6.4, xcodegen installed | – |
| Machine | macOS 27.3.1, M5 Max, 48 GB, one 1728×1117 pt Retina display | multi-display logic can only be unit-tested |
| Disk | 221 GB free | – |
| Web search | works; also iTunes Search API, HN Algolia, `gh search` by curl/CLI | – |
| Launch an app | works (`open X.app`), frontmost + active | – |
| Screenshot | works, including a single window (`screencapture -l<id>`) | only capture my own windows, never the user's desktop |
| Clicks / keys from outside | **blocked** (no Accessibility grant: cliclick + System Events refused) | debug-only in-app driver that posts real `NSEvent`s through `NSApp`'s queue, so hit-testing, responders, menus and gestures are the real path |
| Foundation Models | `available` (on-device LLM usable now) | app must still work without it |
| Mic / speech | not determined → would prompt | prefer an idea needing neither |
| Accessibility for my app | would prompt | prefer an idea not needing it |
| Code signing | ad-hoc only | fine for local .app |

## Status
- [x] Preflight
- [x] Phase 1: 40 ideas, 6 shortlisted, 3 prototyped, **Dockabye** chosen (UNIQUENESS.md)
- [x] Phase 2: brief + 3 directions (DESIGN_BRIEF.md, design/mockups)
- [x] Phase 3: build
- [x] Phase 4: 7 test rounds, 39 issues found and fixed (ISSUES.md); round 7 was clean
- [x] README, NEEDS_HUMAN, screenshots
- [x] Clean checkout built and launched (see "Final check")

Known issues: none open. What nobody could check is in NEEDS_HUMAN.md.

## How to continue
- Project is generated: `xcodegen` from project.yml. Build script: `scripts/build.sh`.
- NEVER hide/quit the user's own apps in tests: always launch with DOCKABYE_ONLY=<bundle ids> (debug builds).
- Do not trigger real display/Mac sleep while unattended (may lock the screen and block screenshots).
- ImageRenderer.cgImage came out grey (HDR). Use `renderer.render{}` into an 8-bit sRGB CGContext.
- screencapture my window only.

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

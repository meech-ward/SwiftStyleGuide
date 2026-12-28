---
name: sam-swift
description: Write or review Swift using Sam Meech-Ward’s style guide when the user or project wants his preferences. Covers portable Swift, Apple apps, library APIs, concurrency and tests.
license: MIT
---

Use the guide named by the project or user when one is specified. Otherwise run the installed [helper](scripts/guide.sh) once per task. Resolve the path relative to this skill’s directory.

```sh
sh "<skill-directory>/scripts/guide.sh"
```

The helper honours `SAM_SWIFT_GUIDE` for a local copy. Otherwise it checks `main`, printing a single directory whose last component is the Git revision. Use that directory throughout the task. Name the guide revision or local path in your review. Mention any fallback to an older copy.

If an explicit local path fails, report the problem and respect that choice. If the helper is unavailable and no override was requested, use a readable local copy or consult [the guide on GitHub](https://github.com/meech-ward/SwiftStyleGuide) at one revision. Say which parts you couldn’t verify. Never run scripts from a refreshed copy as part of loading the guide.

Read `AGENTS.md` there, then the relevant sections of `STYLE_GUIDE.md`. Add `APPLE.md` for Apple SDK or UI work. Follow links to the Swift chapters, research or examples when a decision needs context. Respect the target project’s explicit decisions and run its relevant checks.

Start at the call site. Explain what a change buys the caller and which behaviour a test should demonstrate. Try promising language features within the task. Leave unrelated working code alone.

# Swift Style Guide changelog

[Guide home](README.md) · [Review the guide](REVIEW.md)

This tracks changes a reader or a project adopting the guide might care about. The versions refer to the guide. The Swift toolchain and individual libraries have their own versions.

## Unreleased

- Added a [runnable example](Examples/ReviewedEdit.swift) of two windows editing one limit. [Which edit did I approve?](Research/ReviewedEdits.md) explains how to protect a draft and what to tell someone when a reply goes missing.
- Clarified [when an operation finishes](STYLE_GUIDE.md#operations). Added [direct navigation and shared menu checks](APPLE.md#6-review-the-actual-experience) and a [search that stops before the reply arrives](Examples/LatestSearch.swift).
- Fixed a terminal prompt that could stall `sam-swift` after a failed download. [Update the installed skill](README.md#use-it-with-your-agent) to get the fix.
- Added [CI guidance](Research/ContinuousIntegration.md#check-that-the-right-thing-ran) for missing tests and different dependency versions in the app and its tests.
- Clarified [what to publish when retrying](Research/ReadingState.md#what-can-a-reader-act-on) so a consumer can safely decide when to stop.
- Added a [window reopening check](APPLE.md#4-match-work-to-the-lifetime-that-needs-it) for saved selections after an explicit stop.
- Clarified when a [function argument](Swift/ProtocolsAndDependencies.md#if-i-only-need-one-function-give-me-the-function) needs `@Sendable` and why the caller’s cancellation flag can differ from a thrown cancellation.
- Added [a snapshot and subscription example](Examples/CurrentAndChanges.swift). Clarified how to target delayed commands, apply a fallback after a successful lookup and test the installation instructions in a fresh consumer.
- Added [sam-swift](skills/sam-swift/SKILL.md) with project installation, guide updates, offline fallback and a local override.
- Added a starting point for reading the guide, trying it with an agent, and adapting it to a project.
- Organized [Swift decisions](Swift/README.md), [research](Research/README.md), and [runnable examples](Examples/README.md) by the questions they answer.
- Added [contribution instructions](CONTRIBUTING.md) and the [MIT license](LICENSE) for the guide, examples and skill.
- Clarified [local error handling](STYLE_GUIDE.md#guard-success-and-handle-failure-in-place). Prefer a guard when success continues. Try a short catch or one terminal switch when it makes recovery simpler.
- Added [a repeat search](Examples/LatestSearch.swift) and [language experiments](Examples/LanguageChoices.swift). Distinguished stopping a backup from setting a task’s cancellation flag.
- The skill now names the guide it used. Refreshes publish complete copies and leave existing readers alone. Use a local copy for repeatable team reviews.
- Updated the reference builds to Swift 6.4.4 on Linux and Xcode 27.3 on macOS. The examples still target Swift 6.4. Checks now compile the Swift chapter and research snippets where Python is available and verify the named tests ran.

## 1.0 · December 2026

The first standalone edition covers portable Swift and Apple platform additions, with agent instructions, formatter settings, and runnable examples. Its reference environment is Swift 6.4 in Swift 6 language mode and Xcode 27.1 for Apple targets.

The examples cover typed recovery, cancellation, reading a coherent snapshot, and a SwiftUI screen that keeps its final value when observation ends.

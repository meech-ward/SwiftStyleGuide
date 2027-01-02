# Run the examples

[Swift guide](../STYLE_GUIDE.md) · [Apple platforms](../APPLE.md) · [Research](../Research/README.md)

Start in the root of the guide with Swift 6.4. The portable examples run on Linux and macOS. The Mac checks use macOS 26 or newer and full Xcode. If your shell selects Command Line Tools, prefix each Swift command with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

## Start with a small package

Two kiosks share a [print desk](PrintStudio/README.md). What should happen if the same person joins the queue at both kiosks at once?

```sh
swift test --package-path Examples/PrintStudio
swift run --package-path Examples/PrintStudio KioskDemo
```

Read the [caller](PrintStudio/Sources/KioskDemo/main.swift), [implementation](PrintStudio/Sources/PrintStudio/PressDesk.swift), and [tests](PrintStudio/Tests/PrintStudioTests/PressDeskTests.swift). The tests show the ordinary queue, simultaneous requests, and what happens when an old screen tries to cancel a new ticket.

## Try one decision in isolation

- [ReviewedEdit.swift](ReviewedEdit.swift) checks what happens when two windows edit one setting and a refresh arrives before Save.
- [LatestSearch.swift](LatestSearch.swift) submits the same search twice. An old reply can’t clear the new spinner and an old error can’t replace a successful empty result. It also checks that a stopped search stays idle when a match arrives.
- [LanguageChoices.swift](LanguageChoices.swift) counts predicate calls and shows how a protocol requirement changes the media type a caller receives.
- [FirstTen.swift](FirstTen.swift) counts how many times a predicate runs when you only need ten matches.
- [LocalFailure.swift](LocalFailure.swift) compares a guard, a short catch and a terminal switch on the same typed lookup. [CheckMightFail.sh](CheckMightFail.sh) also runs the optional MightFail version on a Mac.
- [ReadingState.swift](ReadingState.swift) shows two correct reads producing an impossible total. It also shows why the end of a stream can mean the owner went away.
- [ImportProgress.swift](ImportProgress.swift) shares one observable snapshot between a worker and a reader. The SwiftUI view compiles on the Mac.
- [CurrentAndChanges.swift](CurrentAndChanges.swift) shows how a change can fall between a read and a subscription, and why a delayed reader needs the original session.
- [OrderedCallbacks.swift](OrderedCallbacks.swift) uses a sensor that reuses a mutable object. [DeferredCommands.swift](DeferredCommands.swift) checks which commands actually reach a connection as it closes.
- [BackupState.swift](BackupState.swift) and [SharedBackupPanel.swift](SharedBackupPanel.swift) show what an Apple app can display while an operation is stopping.

To try just the [two reads](ReadingState.swift), run this from the guide root. The first line of output should read `Two reads gave 3. Committed totals were 2 and 4.`

```sh
work=$(mktemp -d)
swiftc -swift-version 6 -parse-as-library Examples/ReadingState.swift -o "$work/check" && "$work/check"
```

Run the standalone checks in Debug and optimized builds with Bash and Perl. The script also compiles [CheckIsolation.swift](CheckIsolation.swift) twice to check that the compiler rejects a shared mutable draft for the expected reason.

```sh
bash Examples/CheckExamples.sh
```

## Check your tools

[Formatting/](Formatting/) has editor settings and a deliberately unformatted input for the [formatter comparison](../Research/Formatting.md). [CheckCI.sh](CheckCI.sh) builds disposable packages with intentional mistakes for the [CI experiment](../Research/ContinuousIntegration.md). See [the contributor checks](../CONTRIBUTING.md#verify-the-guide) for the full run.

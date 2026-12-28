# A small package from call site to test

Two kiosks in the same process share one print desk. A volunteer calls the next member. A kiosk can leave the line using the ticket on its screen. The program stores the line in memory and reads it on demand. A restart opens a fresh desk.

Start with the [kiosk](Sources/KioskDemo/main.swift), then read the [library](Sources/PrintStudio/PressDesk.swift) and the [five tests](Tests/PrintStudioTests/PressDeskTests.swift). Run these commands here with Swift 6.4 on Linux or macOS 26 and newer. On a Mac use full Xcode. If `xcode-select -p` prints `/Library/Developer/CommandLineTools`, prefix each command with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

```sh
swift test
swift run KioskDemo
```

- The demo targets recent Macs and Linux. The macOS 26 minimum describes this sample’s audience. For another package, [choose and verify deployment targets](../../APPLE.md#1-check-the-oldest-runtime-you-support) for its own consumers.
- The [manifest](Package.swift) enables `.enableUpcomingFeature("ApproachableConcurrency")` on each target. A separate executable proves the library exposes enough to use from another module.
- An actor owns one line. Checking for an existing ticket and appending a new one happen in the same turn. Two concurrent requests can arrive in either order. One member still has only one ticket. The test shows what callers can expect. Its two `async let` bindings don’t force a particular interleaving.
- The display asks for a single value and computes a place from it. A second kiosk can act immediately afterward. A leave request carries the ticket the person saw. The desk returns `false` if that ticket is gone or belongs to another desk.
- A ticket's visible number is unique only at one desk. Replacing the desk might produce ticket 1 for the same person again. The last test catches a common mistake where an old button would remove the new ticket. The private issuer identity makes that request harmless.
- A short queue justifies the simple array. If removing the first element or searching a large line becomes expensive, measure the real workload before choosing an index or a different collection.

A separate process would need a shared authority for the line. A live kiosk could add a sequence of snapshots if it must refresh between actions. Neither change requires the display to own the queue.

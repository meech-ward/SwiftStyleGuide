# Which failures should stop a merge?

[Guide home](../README.md) · [Testing](../STYLE_GUIDE.md#9-test-the-promise-a-caller-relies-on) · [Reproduce the SwiftPM checks](../Examples/CheckCI.sh)

Start with the mistake a check can catch. A package that changes a pure calculation and an app that changes its minimum OS have different reasons to run CI.

## When to run each check

| When | What to check |
| --- | --- |
| Each code change | Verify formatting, build affected targets in Debug and run the relevant behavioural tests on the selected stable toolchain. Reject compiler warnings in owned code, including tests. |
| Before merging a change that could behave differently in Release | Build the affected product in its shipping configuration. Exercise the behaviour that Debug could miss. |
| When a specific promise could break | Exercise that promise before merge. Build an external consumer of a changed public API, launch on the minimum runtime after an availability change, or reproduce a cancellation race with controlled ordering. |
| Periodically, where useful | Exercise additional toolchains and platforms. Run sanitizers or stress tests where they have found real problems. A new toolchain can report upcoming work before it becomes the project's default. |
| Before shipping | Build the optimized product, exercise its critical behaviour, and verify each claimed platform and minimum version. Test the relevant differences between platforms. A library should also resolve and build in a clean downstream project. |

**Release builds are required before shipping.** If every merge deploys, check every merge before deployment. For other projects, ask during review whether Debug can exercise the changed code. Consider conditional compilation, compiler settings, optimization, linking and packaging. Keep this a review decision so the project can start with a simple workflow.

For example, the [report tests](../STYLE_GUIDE.md#9-test-the-promise-a-caller-relies-on) cover a change to the display rule. A change inside `#if !DEBUG` needs a Release build before merge. In the [SwiftPM experiment](../Examples/CheckCI.sh), the Debug test passed even with a deliberate compiler error inside that branch. Running `swift build -c release` caught it.

Confirm the test command built the relevant app, executable, library or extension before dropping a separate build step. A Release build can catch a compilation failure by itself. Run tests in Release when they exercise a risk that depends on the configuration. Repeat the full suite only when that adds useful evidence.

### Where do I start in a Swift package?

For a package with `Sources` and `Tests`, run these from the package root. Build any affected targets the test command leaves out. For apps, use the project’s build and test schemes.

```sh
swift --version
swift test
swift format lint --recursive Sources Tests
```

The compiler checks types, isolation, and availability. The formatter checks mechanical conventions. Tests show how the API behaves. In review, ask whether the API solves the right problem and what each abstraction buys the caller. [Decide which checks to enforce](#check-that-the-right-thing-ran) and build the shipping configuration before release.

## What counts as building an external client?

Compile a separate target that imports the public module and uses its members from the files people would actually write. Use the consumer's isolation and upcoming-feature settings. When a dependency appears in the public API, try [stricter member import visibility](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0444-member-import-visibility.md). A public type alias can still leave a caller needing to import the original module to use one of its methods.

An ordinary build also catches diagnostics that a syntax or type check can miss. In [this example](../Examples/CheckIsolation.swift) an editor owns a mutable draft. Returning its title gives the screen a safe snapshot. Returning the draft itself would let code on another actor reach the same mutable object.

From `Examples`, compare the following commands with Swift 6.4.

~~~sh
work=$(mktemp -d)
swiftc -swift-version 6 -enable-upcoming-feature ApproachableConcurrency -c CheckIsolation.swift -o "$work/snapshot.o"
swiftc -swift-version 6 -enable-upcoming-feature ApproachableConcurrency -D REFERENCE -typecheck CheckIsolation.swift
swiftc -swift-version 6 -enable-upcoming-feature ApproachableConcurrency -D REFERENCE -c CheckIsolation.swift -o "$work/reference.o"
~~~

The first command succeeded on macOS and Linux. The middle one also succeeded on the tested toolchains. Only the last command diagnosed the invalid transfer. A compiler can move a diagnostic earlier in a future release. A regression test should require the full build to reject the bad transfer for the expected reason. It need not require the type check to miss it.

## Scope warnings to the code you control

In a temporary Swift 6.4 project, `swift test -Xswiftc -warnings-as-errors` failed on a warning in a local package dependency. Setting the rule on the library and test targets caught their warnings while allowing the dependency to warn.

For a manifest using Swift tools 6.2 or later, [SE-0480](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0480-swiftpm-warning-control.md) supplies a target setting. Here is a CI-only example. Pass `checks` as `swiftSettings` on each target the project owns.

```swift
let checks: [SwiftSetting] = Context.environment["REPORTS_STRICT"] == "1"
  ? [.treatAllWarnings(as: .error)] : []
```

Set `REPORTS_STRICT=1` in that project's CI. A package-specific [environment variable](https://developer.apple.com/documentation/packagedescription/context/environment) keeps the setting under the project's control. The experiment used a path dependency. SE-0480 describes separate rules for remote dependencies. Keep an older manifest compatible while deciding whether a tools upgrade is justified.

## Check that the right thing ran

- **Test selection** · On the tested toolchain a [`swift test`](https://docs.swift.org/main/documentation/packagemanagerdocs/swifttest/) filter that matched nothing printed a warning and exited successfully. Prefer running a small suite directly. When filtering, verify the expected suite ran using fresh test results. An empty report cannot establish success. If documentation promises a specific example, check that case by name. An unrelated passing test can hide its absence in a count.
- **Xcode schemes** · In one Xcode 27.3 package, `build-for-testing` succeeded with no test configurations in the `.xctestrun` file. Selecting the package scheme built the intended suite. Check what actually ran on each destination.
- **App dependencies** · A command-line test and an Xcode app can use the same local package and still build different versions of a dependency. In a Swift 6.4 trial with a local 2.0.1 tag, updating the package moved the tests to 2.0.1 while the app stayed on 2.0.0. [SwiftPM](https://docs.swift.org/main/documentation/packagemanagerdocs/resolvingpackageversions/) and [Xcode](https://developer.apple.com/documentation/xcode/building-swift-packages-or-apps-that-use-them-in-continuous-integration-workflows) can each have a `Package.resolved`. For an app, commit the resolutions you ship. Where the builds need to agree, check the selected revisions of the shared dependencies after an update.
- **Formatting** · In a clean, disposable CI checkout, format the agreed files and fail on a diff. [Strict lint](https://github.com/swiftlang/swift-format) also rejects findings that formatting leaves alone. Adopt individual lint rules deliberately. [This guide](../Scripts/check.sh) accepts the Swift 6.4 defaults with [these overrides](../.swift-format). Revisit the findings before changing the toolchain.
- **Older projects** · Separate existing warnings and broad formatting changes from feature work. Deal with the existing findings or record specific exceptions before enabling a blocking check. Verify a new violation actually fails the job.

Run `bash Examples/CheckCI.sh` from the guide folder with Swift 6.4 and a test-capable toolchain. It builds temporary packages, introduces deliberate failures and verifies their diagnostics. This is a toolchain experiment to revisit when Swift changes. It adds no recurring job to a project.

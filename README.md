# Swift style guide

**Version 1.0 · December 2026** · [Reference versions and updates](#when-swift-changes)

Write Swift that reads naturally at the call site. Prefer pure functions, inferred local types and explicit effects. Give types a job, such as protecting an invariant, representing a choice or owning a resource. Keep the same rules useful in a command-line tool, a server, a library and an app.

**New thing? Hell yeah, let’s try it.** Look at every new feature. Wherever one fits, [try it on real code](STYLE_GUIDE.md#try-new-features) even if the current solution works well. Lean towards keeping improvements. The more an upgrade costs users, the more it should improve the project.

## Start here

**Building a small Swift package?** Start with [a print studio and two kiosks](Examples/PrintStudio/README.md). Follow the public calls into a small library, its manifest and five tests. The [base guide](STYLE_GUIDE.md) explains the decisions. Read the Apple sections when a target uses those frameworks.

| If you are working on… | Read |
| --- | --- |
| A Swift package, server, command-line tool or shared domain code | [Base Swift guide](STYLE_GUIDE.md) |
| Designing, revising or publishing a library | [Reconsider the whole design](STYLE_GUIDE.md#reconsider-the-whole-library-design) · [Release policy](STYLE_GUIDE.md#maintain-the-current-release) · [Can an older compiler still get a fix?](Research/ToolchainSupport.md) |
| Everyday implementation choices | [Values, functions and collections](Swift/ValuesAndFunctions.md) |
| Setting up a formatter | [How do Xcode, other editors and the CLI agree?](Research/Formatting.md) · [Shared configuration](.swift-format) |
| Choosing CI checks | [Which failures should stop a merge?](Research/ContinuousIntegration.md) · [SwiftPM experiment](Examples/CheckCI.sh) |
| Naming and grouping related functions | [Methods, free functions and static namespaces](Swift/ValuesAndFunctions.md#use-swifts-natural-home-for-a-function) |
| Awaiting work in a loop or consuming an asynchronous sequence | [Loops and asynchronous work](Swift/ValuesAndFunctions.md#loops-and-asynchronous-work) |
| Reading changing state or switching what a view displays | [One snapshot per decision](Research/ReadingState.md) · [What should the first frame show?](APPLE.md#what-should-the-first-frame-show) |
| Deciding what a slow or late subscriber receives | [Event delivery and recovery](STYLE_GUIDE.md#events) |
| Preserving callback order or sharing a Dispatch queue (GCD) | [Do I need a serial queue or a custom executor?](Research/CallbacksAndQueues.md) · [Runnable comparison](Examples/OrderedCallbacks.swift) |
| Choosing between a direct result and a job | [Operations and optional progress](STYLE_GUIDE.md#operations) |
| Deciding when to override concurrency defaults | [Caller isolation, CPU work and task priority](STYLE_GUIDE.md#spend-concurrency-where-it-helps) |
| Choosing the default actor for an Apple target | [Default isolation by target](APPLE.md#choose-the-default-isolation-for-each-target) |
| Coordinating screens, swipes, deep links and sign-in | [Navigation as application logic](APPLE.md#treat-navigation-as-application-logic) · [Who owns navigation and screen state?](Research/NavigationAndPresentation.md) |
| Deciding where to handle an error | [Choosing an error type](STYLE_GUIDE.md#choose-the-error-the-caller-needs) · [Keeping the success path flat](STYLE_GUIDE.md#guard-success-and-handle-failure-in-place) · [Runnable comparison](Examples/LocalFailure.swift) |
| Interfaces, extensibility or testability | [Protocols and dependencies](Swift/ProtocolsAndDependencies.md) |
| Sharing dependencies across features | [Feature assembly and resource lifetimes](Swift/ProtocolsAndDependencies.md#assemble-features-where-their-dependencies-live) |
| Supplying dependencies to SwiftUI views | [Arguments or environment](APPLE.md#choose-between-arguments-and-the-environment) · [Who chooses where a conversation opens?](Research/NavigationAndPresentation.md#who-chooses-where-a-conversation-opens) |
| Sharing algorithms and default implementations | [Protocol extensions](Swift/ProtocolsAndDependencies.md#decide-what-belongs-in-an-extension) |
| Deciding what belongs in a module and when to generalize | [Responsibilities and shared behaviour](STYLE_GUIDE.md#8-put-policy-where-it-belongs) |
| A framework adapter, app or extension on an Apple platform | [Base Swift guide](STYLE_GUIDE.md) and the relevant parts of [Swift on Apple platforms](APPLE.md) |
| A change under review | [Swift review questions](STYLE_GUIDE.md#review-a-change) and [Apple experience checks](APPLE.md#6-review-the-actual-experience) when applicable |
| Instructions for a coding agent | [Reusable AGENTS.md](AGENTS.md) |

Use the guide by target. A package shared between a server and an iPhone app can use the base alone. SwiftUI, framework queues and app lifecycle belong in the Apple targets that encounter them.

**How to read the guide** · Separate what the language guarantees, what Swift programmers expect and what we prefer when several approaches work. **House style** records agreed defaults.

| Kind of guidance | How to evaluate it | Example |
| --- | --- | --- |
| Language behaviour | Check the specification and a small program. | [An extension-only member can change which implementation runs.](Swift/ProtocolsAndDependencies.md#a-difference-you-can-test) |
| Cost | Identify a resource and measure it on representative inputs. | [Stopping at the first match can save predicate calls.](Swift/ValuesAndFunctions.md#pick-the-algorithm-before-the-syntax) |
| Swift convention | Check the API guidelines and comparable standard library APIs. | [Use a member when the operation has a natural receiver.](Swift/ValuesAndFunctions.md#use-swifts-natural-home-for-a-function) |
| House style | Pick a consistent default and show a reason to depart from it. | [Infer local types until an explicit type conveys useful information.](Swift/ValuesAndFunctions.md#infer-locals-when-the-expression-tells-the-story) |

## Find a rule

| Swift | Apple additions |
| --- | --- |
| [Toolchains and portability](STYLE_GUIDE.md#1-choose-the-toolchain-deliberately) | [Deployment targets and API availability](APPLE.md#1-check-the-oldest-runtime-you-support) |
| [Call sites](STYLE_GUIDE.md#2-write-the-call-site-first) · [Failure](STYLE_GUIDE.md#4-keep-failure-local-and-explicit) | [Framework adapters](APPLE.md#5-adapt-apple-frameworks-at-the-boundary) |
| [Modelling data](STYLE_GUIDE.md#3-model-the-facts-the-caller-needs) · [State, events and operations](STYLE_GUIDE.md#5-separate-state-events-and-operations) | [SwiftUI storage](APPLE.md#3-choose-swiftui-storage-by-ownership) |
| [Isolation and concurrency](STYLE_GUIDE.md#6-choose-isolation-and-concurrency-separately) | [Main actor and UI handoff](APPLE.md#2-keep-the-main-actor-available-for-ui-work) |
| [Task lifetime](STYLE_GUIDE.md#7-give-work-an-owner-and-an-end) · [Architecture](STYLE_GUIDE.md#8-put-policy-where-it-belongs) | [View and scene lifetimes](APPLE.md#4-match-work-to-the-lifetime-that-needs-it) |
| [Tests as usage examples](STYLE_GUIDE.md#9-test-the-promise-a-caller-relies-on) · [Code style](STYLE_GUIDE.md#10-make-code-easy-to-scan) | [Experience checks](APPLE.md#6-review-the-actual-experience) |

## Use it in a project

These files travel together and require no dependency. One option is to place this folder at `docs/swift/`. To use the guide across the repository, add a reference in the project's existing root instructions. A nested agent file alone has limited scope.

```markdown
For Swift changes, read docs/swift/AGENTS.md and follow the linked guidance
for the targets being changed.
```

Match enforcement to the decision.

| Mechanism | What it can establish |
| --- | --- |
| Swift compiler and target builds | Language mode, actor isolation, type safety, platform availability |
| Formatter and lint | Agreed mechanical conventions such as indentation and wrapping |
| Behavioural tests | Examples of the promised behaviour, important edge cases and regressions |
| Human and agent review | Whether the API expresses the right contract and whether an abstraction earns its cost |

For a SwiftPM project with `Sources` and `Tests`, start with these checks on ordinary code changes. Build any affected targets the tests leave unchecked. Use the project's build and test schemes for app targets.

```sh
swift --version
swift test
swift format lint --recursive Sources Tests
```

Before shipping, build the release candidate in its shipping configuration and verify critical behaviour. For SwiftPM, use `swift build -c release`. The starter lint command gives feedback. For enforcement, [compare the formatted result](Research/ContinuousIntegration.md#check-that-the-right-thing-ran) and decide which lint diagnostics to enforce. Build and verify the Release configuration before merge when a change could behave differently there. If each merge deploys, check each merge before deployment.

## Verify the guide

From this folder run [the same command as CI](Scripts/check.sh) with Swift 6.4, Bash and Perl.

```sh
bash Scripts/check.sh
```

On macOS use macOS 26 or newer, full Xcode and Python 3.9 or newer. To select Xcode just for this check, run `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer bash Scripts/check.sh`. The Mac job always checks local Markdown links and matches the import examples in the two chapters to the runnable code. On Linux the Markdown checks run when Python 3.9+ is installed.

The script verifies formatting on copies, runs the [standalone examples](Examples/CheckExamples.sh) in Debug and optimized builds, checks a deliberate isolation diagnostic, runs the [PrintStudio tests](Examples/PrintStudio/) and checks the Release demo's output. It runs the [native observation example](Examples/ImportProgress.swift) on both platforms. On the Mac it also compiles the SwiftUI views and runs the backup model. Inspect the rendered UI separately.

[GitHub Actions](.github/workflows/check.yml) checks pushes to main and pull requests on macOS and Linux. The Mac job also runs [`bash Examples/CheckMightFail.sh`](Examples/CheckMightFail.sh) to exercise the optional failure helper. That separate check fetches MightFail 0.3.0. Use **Run workflow** to include the [CI experiment](Examples/CheckCI.sh), or run `bash Examples/CheckCI.sh` on a Mac to see which intentional mistakes the toolchain catches.

The guide uses its own [`.swift-format`](.swift-format) for the runnable examples. To adopt it in a project, [copy the file to the project root](Research/Formatting.md#set-up-a-project). See [the CI notes](Research/ContinuousIntegration.md) for the difference between formatting, lint and compiler warnings.

## When Swift changes

Use the [update review or fresh review](REVIEW.md) for a new toolchain or an independent second opinion. Each includes a prompt you can paste into a new session.

**Reference environment** · Swift 6.4, Swift 6 language mode, Xcode 27.1 for Apple examples. These versions describe the examples. Each project chooses its own support window.

Keep the reason for a rule separate from the spelling that works today. For example, a consumer that counts every event must still see two identical consecutive events. A future native API can replace an adapter once it preserves that guarantee.

1. Review each new feature in the [Swift release announcements](https://www.swift.org/blog/) and the release notes for the SDKs the project uses. Read relevant [Swift Evolution](https://www.swift.org/swift-evolution/) proposals. Verify what shipped, what needs a flag and what changed by default.
2. Ask where each feature could help, including places the guide already considers settled. [Try every plausible fit](STYLE_GUIDE.md#try-new-features). Revisit earlier experiments when an upgrade cost disappears.
3. Recheck the [compiler, manifest, language settings and runtime](STYLE_GUIDE.md#1-choose-the-toolchain-deliberately) separately. Build the examples and test behaviour on the new toolchain and the oldest configurations the project still promises. Document migration work for public clients.
4. Update the examples, reference environment and review instructions together. Retain a compatibility note only while a supported target needs it. Reopen a decision when its original reason no longer holds.

When revisiting a decision, compare real call sites one question at a time. Record the chosen rule, its reason, a useful exception and how to verify it. Keep app-specific decisions in the app.

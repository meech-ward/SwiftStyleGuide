# Swift on Apple platforms

[Guide home](README.md) · [Base Swift guide](STYLE_GUIDE.md)

**Apple platform guide** · [Reference versions and updates](README.md#when-swift-changes)

Apply the base guide first. Use the availability, isolation and framework rules below for Apple-specific targets, including headless packages. The view and scene sections apply only to code with those responsibilities. A Swift package used by an iOS app can still be completely portable.

## 1. Check the oldest runtime you support

**New apps** · Choose the minimum OS for the people and devices you intend to reach. An internal package used only by that app can share its minimum. Choose a reusable library’s minimum for the clients it intends to serve. When several versions make sense, prefer the newer minimum, even if today's code works on older systems. That leaves room to use more of the SDK later without raising the minimum or maintaining a fallback.

Before launch, ask who would need to update and who would need a different device. If the intended audience includes a fleet of tablets pinned to an older OS, support that version. If everyone already runs the latest stable OS, start there.

An SDK can expose APIs that some users' devices lack. [Try the new API](STYLE_GUIDE.md#try-new-features) on a system that supports it. Then check which part of the improvement actually requires a newer OS.

**Published apps and libraries** · Before raising an existing minimum, weigh the improvement against the people and devices it would exclude. For a library, include apps that never call the new API. Put availability checks around independent additions. When the feature is central, compare raising the minimum with the cost of building and testing an older path that keeps the same promise.

For example, an iOS 17 client can still read `meter.value` when the library adds an `@available(iOS 26, *)` method returning `Observations`. Raising the whole library to iOS 26 breaks that client's import. If a screen needs live updates on iOS 17, a one-time read cannot fulfil that promise.

Declare minimum versions on the appropriate targets. Keep OS checks at the platform boundary where possible. Before shipping, launch a Release build of a client on the oldest supported runtime and exercise each supported path. [Run this check before merge](Research/ContinuousIntegration.md) when availability or deployment requirements change.

| Native facility | iOS / iPadOS | macOS | tvOS | watchOS | visionOS |
| --- | --- | --- | --- | --- | --- |
| [`@Observable`](https://developer.apple.com/documentation/observation/observable%28%29) | 17 | 14 | 17 | 10 | 1 |
| [`Observations`](https://developer.apple.com/documentation/observation/observations) | 26 | 26 | 26 | 26 | 26 |
| [`withContinuousObservation`](https://developer.apple.com/documentation/observation/withcontinuousobservation%28options%3Aapply%3A%29) | 27 | 27 | 27 | 27 | 27 |
| [`ProgressManager`](https://developer.apple.com/documentation/foundation/progressmanager), [`ProgressReporter`](https://developer.apple.com/documentation/foundation/progressreporter) and [`Subprogress`](https://developer.apple.com/documentation/foundation/subprogress) | 27 | 27 | 27 | 27 | 27 |

These are API introduction versions. A product's deployment targets are a separate choice. Use ordinary tracked reads for SwiftUI. Use `Observations` for async snapshots. The continuous callback API can suit integrations that need a retained observation token. Keep the token for the intended lifetime. A feed of individual packets still needs an event source.

For [operations with progress](STYLE_GUIDE.md#operations), keep the direct call available on older targets. A default argument of `nil` still puts `Subprogress` in the function signature. If you support older systems, put that parameter on a separate, availability-gated overload without a default.

## 2. Keep the main actor available for UI work

Put UI operations, UI-owned mutations and framework calls with a main-thread contract on the main actor. Keep the rest of the system usable without a screen. A background recorder should be able to accept and store samples without asking the main actor to process every sample.

- Keep view construction and `body` cheap. Avoid starting sessions, doing synchronous I/O or parsing large payloads during rendering.
- Give high-volume input and mutable domain state an explicit owner. Keep acquisition and processing in the appropriate isolation domain. Transfer small, coherent values to the UI at a frequency it can use.
- Use direct reads when an observable model is already accessible on the UI actor. When it lives elsewhere, expose a snapshot or sequence and make the handoff visible. An update to the UI copy must never become a competing write to the source.
- Measure responsiveness and executor hops with Instruments under a representative workload. Inspect synchronous work surrounding an `await` and tasks that inherit main-actor isolation. See [Embracing Swift concurrency](https://developer.apple.com/videos/play/wwdc2025/268/).
- Start with [Swift's scheduling defaults](STYLE_GUIDE.md#spend-concurrency-where-it-helps). Reach for a Dispatch queue when an SDK requires one, [commands and callbacks need coordinated access](#what-needs-to-share-the-callback-queue), blocking work needs a separate executor, or profiling shows a specific scheduling problem. Keep that choice inside the component that needs it.

### Choose the default isolation for each target

**House style** · Use `MainActor` as the default for new SwiftUI apps and targets devoted to UI. This lets the compiler protect screen state and the code that updates it together. Keep the `nonisolated` default for general-purpose libraries, headless framework adapters and processing code. In a mixed library, mark the UI-facing declarations `@MainActor` explicitly.

The [target setting](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0466-control-default-actor-isolation.md) affects isolation inference in that module. Imported modules keep their own rules. [Caller isolation for async functions](STYLE_GUIDE.md#spend-concurrency-where-it-helps) is a separate choice.

For example, with `MainActor` as the default and `ApproachableConcurrency` enabled, an ordinary async helper in the app can bring an `@concurrent` worker back to the main actor. Use `nonisolated` for a helper that can run wherever it is called. Use `@concurrent` on the async operation that should leave the caller's actor.

For a value declared in a UI target that workers also construct, make the boundary explicit when necessary. The [backup example](Examples/BackupState.swift) uses `nonisolated struct BackupStatus: Sendable`. Its initializer and computed properties are usable away from the main actor. Check the inferred isolation before adding annotations.

Treat a change to an existing target as a migration. Check public APIs and trace expensive work from both a UI caller and a worker. A clean build can still hide a change in where that work runs.

### What should the first frame show?

When an accurate snapshot is already available synchronously, render it immediately and track later changes. If a worker owns it, a read-only snapshot with an explicit tracking signal can serve this purpose. Bind it once in `body`, for example `let batch = job.progress.tracked`. Read the count and label from that value. Here `tracked` is an example of an API a library can provide. With an ordinary main-actor `@Observable` model, read the property directly. Keep the worker free to publish while the main actor is busy.

When the first read genuinely requires suspension, give the waiting state a meaning. A missing first delivery and a delivered value of `nil` can have different meanings. When the source changes, check the first frame again. A previous job's value must never appear under the new job's name. [Check what stays alive when reading updates](Research/ReadingState.md#who-keeps-the-work-alive).

### Does the control represent a value or a request?

Use a toggle when the app can show the current setting. If a remote system accepts On and Off commands but never reports its setting, offer both actions. A toggle that guesses Off makes the user send On first just to request Off. Label the pending request and the last acknowledgment for what they mean.

When two windows control the same session, put shared requests and results with that session. Try closing the initiating window before the reply. Check what the other window shows after success, failure and a change of session.

### Example of a background owner and a UI reader

This view uses [ImportProgress from the base guide](STYLE_GUIDE.md#observable-state). Reading this particular model requires a hop to the import actor, so the initial placeholder is deliberate. The import already exists and can continue after the view disappears. The view owns its last rendered snapshot. It reads the final count and outcome together because the sequence can coalesce changes and end before the last count is displayed. The [runnable example](Examples/ImportProgress.swift) shows how the same 50 rows can mean success, failure or cancellation.

```swift
import SwiftUI

extension ImportSnapshot {
  var label: String {
    switch outcome {
    case nil: "Importing · \(completed) rows"
    case .succeeded: "Imported \(completed) rows"
    case .failed: "Import failed after \(completed) rows"
    case .cancelled: "Import cancelled after \(completed) rows"
    }
  }
}

@MainActor
struct ImportStatus: View {
  let progress: ImportProgress

  var body: some View {
    ImportCount(progress: progress)
      .id(ObjectIdentifier(progress))
  }
}

@MainActor
private struct ImportCount: View {
  let progress: ImportProgress
  @State private var displayed: ImportSnapshot?

  var body: some View {
    Group {
      if let displayed {
        Text(displayed.label)
      }
      else {
        ProgressView("Reading progress")
      }
    }
    .task {
      let snapshots = await progress.snapshots()
      for await value in snapshots {
        guard !Task.isCancelled else { return }
        displayed = value
      }
      let final = await progress.status
      guard !Task.isCancelled else { return }
      displayed = final
    }
  }
}
```

This example requires the runtime for `Observations`. A high-rate producer may still need to limit how frequently it publishes display snapshots. Coalescing alone does not enforce a frame rate.

### One reader or several

Compare the [single backup row](Examples/BackupState.swift) with the [shared backup panel](Examples/SharedBackupPanel.swift). Both use the same actor. The row consumes snapshots into local `@State`. The panel owns one task and an `@MainActor @Observable` display. Its label and Stop button both read that display synchronously. A small parent can also pass the value and a Stop action directly to its children.

Build the two backup files together on macOS with full Xcode selected. The backup actor always has a status. The row's `displayed` value starts at `nil` because the view hasn't received its first snapshot yet. SwiftUI can render “Reading status…” until that arrives. If the parent already has a snapshot, it can provide the initial display value.

The display can lag behind the worker. Disable Stop when the displayed phase warrants it, and let the actor decide whether to accept the command. A lock around a getter gives SwiftUI no signal to render again.

## 3. Choose SwiftUI storage by ownership

**House style** · Give each presentation decision to the smallest owner that can keep it consistent for its whole lifetime. Model state explicitly when it must survive view replacement, coordinate screens or respond to external events.

| Situation | Starting point |
| --- | --- |
| A selection, draft or disclosure state belongs to this view | Private `@State` |
| This view owns an observable reference for its SwiftUI identity | Private `@State` with a cheap, side-effect-free initial value |
| A parent supplies an observable reference and the child only reads | An ordinary `let` property |
| A child edits a value owned by its parent | `@Binding` to the editable value |
| A control needs a binding to an intentionally writable observable property | `@Bindable` |
| A view should inherit context from its surroundings | Consider [`@Environment`](#choose-between-arguments-and-the-environment) |

The reference rows above assume Observation (`@Observable`). With an existing Combine `ObservableObject`, use `@StateObject` when the view owns the object and `@ObservedObject` when the parent supplies it.

Read an existing observable model directly when it already supplies what the view needs. SwiftUI tracks the properties read during rendering, including reads inside computed properties. Derive labels, counts and button availability from those facts.

If a library offers [tracked and untracked reads](STYLE_GUIDE.md#observable-state), read the tracked value in the view and pass it to a pure formatter, for example `Text(formatCount(job.completed))`. A display getter isolated to `@MainActor` lets the compiler catch an accidental move into a nonisolated helper. Keep the untracked read available for deliberate one-time decisions, including those on the main actor.

Introduce a feature model when it owns decisions such as validating a draft, coordinating retries or deciding whether an editor can close. One screen can justify this. Keep private interaction state such as focus and text selection in the view.

A feature model can also reconcile a user's request with device state. For a hardware toggle, the requested setting, the setting the device confirmed and a pending operation are separate facts. Reverting an optimistic toggle on failure must not trigger another device write.

If a save reply goes missing, show what you know. “The limit is now 12” may be true even when “Your save succeeded” is a guess. After reconnecting, refresh the reading and [keep the draft separate](Research/ReviewedEdits.md). If the values match, let the person finish without sending another command. If the item is gone, let them copy their draft and close the editor.

See Apple's guidance on [model data](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app), [State](https://developer.apple.com/documentation/swiftui/state) and [Bindable](https://developer.apple.com/documentation/swiftui/bindable).

### Choose between arguments and the environment

**House style** · If I moved this view to another window or panel, should it automatically use a different dependency?

Use that question as a starting point for each dependency. If the answer is yes, consider `@Environment`. Prefer initializer arguments for the data and actions the caller chooses. When either works, an ordinary argument can make a direct call clearer, while the environment can spare intermediate views from forwarding something they never use.

For example, an inbox can inherit the current window's navigation and pass a conversation and an `open` action to each row. A button labelled “Open in main window” has a specific destination even inside another panel. Pass that action explicitly.

Keep [feature assembly](Swift/ProtocolsAndDependencies.md#assemble-features-where-their-dependencies-live) with the owner of the resources. See [Who chooses where a conversation opens?](Research/NavigationAndPresentation.md#who-chooses-where-a-conversation-opens) for the nested panel example and the tradeoff when a dependency is missing.

### Treat navigation as application logic

Give each independently navigable window its own selection and history. Keep a path for each section that should remember its place. A notification can then open a conversation before the inbox appears.

For example, `navigation.page = .chats` resumes whatever was open in Chats. Calling `navigation.openConversation(42)` can replace the Chats path so Back returns to the inbox. Both preserve the Feed history.

Keep one source of truth for the current destination and what Back will do. Let SwiftUI or UIKit handle gesture progress, animation and cancellation. A cancelled swipe leaves the history intact. Changing the container should preserve the navigation rules.

See [Who owns navigation and screen state?](Research/NavigationAndPresentation.md) for the Swift example, layout comparisons and restoration tests.

## 4. Match work to the lifetime that needs it

When sign-in can replace a whole interface, check [which state survives a change of account](Research/NavigationAndPresentation.md#what-happens-at-sign-out). A new navigation model and a new view identity reset different things.

When a row switches from one job to another, [`.id(_:)`](https://developer.apple.com/documentation/swiftui/view/id%28_%3A%29) on the child that owns its display state resets that state with the job. Changing only the task ID restarts work but can leave the old job's value available to the new job's first body evaluation. Apply identity changes narrowly to preserve unrelated edits and focus elsewhere. If the row represents the same job across refreshes, use its stable job ID.

Use [`.task(id:)`](https://developer.apple.com/documentation/swiftui/view/task%28id%3Aname%3Apriority%3Afile%3Aline%3A_%3A%29) for work scoped to a view and an input. SwiftUI can cancel the task when the view disappears and restarts it when the ID changes. Make the work cooperate with cancellation. Check that a result still belongs to the current input before committing it. Avoid escaping that lifetime by launching an untracked task inside the modifier.

A second submission of “Ana” can be a retry. [The search screen](Examples/LatestSearch.swift) gives each submission a new identity and uses `.task(id: request?.id)`. Cancellation can save work. Checking that identity just before updating the screen keeps an old error from replacing newer results or clearing a newer spinner. The check works whichever task finishes first.

A view can own a search for nearby devices. A session used by several windows belongs to a longer-lived owner. Closing a window can stop its observation while another window keeps recording. When a view initiates an action that must outlive it, delegate the action to the appropriate owner.

[Scene phase](https://developer.apple.com/documentation/swiftui/scenephase) reflects a particular scene from a view and aggregates scenes at the app level. Identify the scope before reacting to a lifecycle change. Moving work off the main actor supplies no permission to run while an app is suspended.

Persist durable choices separately from runtime facts. A saved device identifier means the user selected it. On launch, check availability, permissions, connection and required capabilities again. Give the user a way to recover if the saved resource has disappeared.

Try an explicit Stop, close the last window, then reopen it while the resource is unavailable. When it returns, check what starts automatically and which action the user can take. If Stop still applies, show a way to resume. A spinner needs actual work behind it.

## 5. Adapt Apple frameworks at the boundary

Understand the underlying callback contract before promising an async result. Keep framework objects, delegate registration, pending requests and teardown together where the SDK permits them to be used. A framework may deliver callbacks on a queue you select or on one it specifies. Wrapping the delegate in an actor alone does not change the delivery queue.

- Use native async APIs when their semantics fit. For a delegate API, identify how events are ordered and requests are correlated. Preserve callback order before launching independent work.
- Keep non-Sendable native objects in their owning isolation domain. Pass transferable values such as identifiers, parsed records or byte snapshots across it. Use [isolated conformances](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0470-isolated-conformances.md) where the isolation contract really holds.
- Decide exactly when a reference becomes invalid. Preserve an existing reference during incremental discovery while it still represents the same live object. On invalidation, end affected listeners and resolve affected waits. Ignore callbacks from expired sessions.
- Reproduce the callback sequences that put a promise at risk. For example, if a late response can complete the wrong request, drive that order explicitly. Check radio delivery and background behaviour on real devices when those are the behaviours in question.

### What needs to share the callback queue?

**House style** · Start with a small adapter that keeps live objects and commands where the framework permits them. Capture values during the callback. When order matters, feed one consumer in source order.

Use an actor on the framework's serial queue when the framework allows it and doing so lets one owner coordinate commands and callbacks that access the same mutable objects. For example, a discovery callback might update the dictionary that `connect(id)` reads. If the adapter already handles both accesses, a regular actor can process the snapshots. High event volume alone is a poor reason to add a custom executor.

Review one command that can overlap a callback and one final event just before shutdown. Check which code can touch the live object and what a slow reader actually receives. See [the queue comparison and experiments](Research/CallbacksAndQueues.md#share-a-queue-when-access-must-be-coordinated).

| Framework | What the API specifies | Implication |
| --- | --- | --- |
| [Core Bluetooth](https://developer.apple.com/documentation/corebluetooth/cbcentralmanager/init%28delegate%3Aqueue%3Aoptions%3A%29) | Central events arrive on the supplied queue, or the main queue for `nil`. | Check which commands also touch the adapter's mutable state. |
| [AVFoundation video capture](https://developer.apple.com/documentation/avfoundation/avcapturevideodataoutput/setsamplebufferdelegate%28_%3Aqueue%3A%29) | Frame delivery requires a serial delegate queue. Blocking it can drop frames. | Keep callback work short and bound the number of retained frames. |
| [Core Data](https://developer.apple.com/documentation/coredata/using-core-data-in-the-background) | A private context owns its queue. | Use `context.perform` and transfer IDs or snapshots. A separate actor queue cannot substitute for the context's own queue. |

Ordering alone cannot identify a response. Core Bluetooth's [characteristic value callback](https://developer.apple.com/documentation/corebluetooth/cbperipheraldelegate/peripheral%28_%3Adidupdatevaluefor%3Aerror%3A%29-1xyna) can report either a read or a notification. A waiting read and an incoming notification can therefore be ambiguous. A wrapper must state what it can guarantee before it resumes a caller.

## 6. Review the actual experience

Start with the ordinary user journey. [Test each rule where a mistake would be visible](STYLE_GUIDE.md#9-test-the-promise-a-caller-relies-on). Use previews or fixtures to explore relevant states such as loading, empty results or permission denial. Automate a UI check when the risk depends on how the screen is wired, rendered or operated. A model test can prove which report to display. Only checking the screen can tell you whether large text hides the Retry button.

Consider accessibility labels and actions, text scaling, localization, input methods and window sizes affected by the change. Verify behaviour on the oldest supported runtime when the change depends on OS availability.

For a view that inherits context, try it under a different provider. Check which actions follow the new context and which keep a specific target. Supply required environment objects in previews and independent entry points too.

For navigation, check the visible destination and what Back does next. Where relevant, cancel a swipe, switch sections, restore an offscreen detail and change accounts while a link is resolving. Verify that another account cannot see the previous user's history or drafts.

Open a detail screen directly in a fresh window. If the user can add a favourite before visiting the list, check that it appears under the right account when the list opens.

Open the same menu in two windows. If both offer **Add to Favourites**, choosing both should leave one favourite. Recheck the account and item when the user acts. If the item is already a favourite, leave it there. A blind `toggle()` would remove it.

For framework work, trace a callback from the OS to its consumers. Which work touches the main actor? What keeps running when a view goes away? What happens after invalidation or reconnection? Include those answers in the tests or the API documentation.

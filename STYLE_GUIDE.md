# Swift style guide

[Guide home](README.md) · [Apple platform additions](APPLE.md)

**Swift 6 language mode** · [Reference versions and updates](README.md#when-swift-changes)

Start with the code someone will write to use the feature. Prefer functions that turn values into values. Give each changing fact an owner. Make work that can fail, wait or affect the outside world easy to see.

This guide applies to a library, server, command-line tool, or app. Apply each section where relevant. An embedded target without Observation can use the same ownership rules. An app with no public API can still design good call sites between features.

## Everyday Swift

- [Values, functions and collections](Swift/ValuesAndFunctions.md) covers local type inference, transformations, loops, extensions and when a type earns its place.
- [Protocols and dependencies](Swift/ProtocolsAndDependencies.md) covers concrete types, functions as inputs, shared implementations and choosing between generics and existentials.

When two approaches compete, first check whether they preserve the same results, errors and effects. Then check the cost that matters to this project. For equivalent solutions, follow established Swift conventions and use the house style to settle the remaining choices. Explain exceptions in terms a future maintainer can check.

## 1. Choose the toolchain deliberately

**House style** · Develop with the latest stable Swift toolchain. Use Swift 6 language mode and let the compiler [check data-race safety](https://www.swift.org/migration/documentation/swift-6-concurrency-migration-guide/enabledataracesafety/). A Swift 6 compiler can build code in an earlier language mode, so verify the target settings.

Keep four choices separate.

| Choice | What it controls |
| --- | --- |
| Compiler used in development and CI | Which compiler, diagnostics and tools run today |
| Package tools version | The minimum tools needed to load the manifest, its available APIs and the default Swift language mode |
| Language mode and upcoming features | The source semantics and checks each target adopts |
| Runtime and platform support | Which libraries and APIs are present where the code runs |

Raising `swift-tools-version` from 5.10 to 6.0 or later also moves targets to Swift 6 mode by default. During migration you can keep Swift 5 mode with `swiftLanguageModes: [.v5]` on the package or choose `.swiftLanguageMode(.v5)` in a target’s Swift settings. Check the actual compiler arguments with `swift build -v`.

Keep platform-specific imports in the targets that need them. Test a claim of Linux support on Linux. Successful compilation on a Mac verifies only the configuration that was built.

### Try new features

**House style** · For every new feature in Swift, its standard library, the toolchain or a framework you use, ask “Where could we use this?” Try each plausible fit on the smallest real example that shows the difference. Use a newer compiler or runtime for the experiment if needed. Leave published minimums alone during the trial.

Compare the caller and the implementation. What gets better, and by how much? A clearer call site can be enough when adoption is cheap. A compiler check that rules out a recurring bug or a native API that removes a dependency can justify asking clients to upgrade. Weigh the benefit against migration work, ongoing maintenance and who would lose access. Lean towards keeping a real improvement.

Check the behaviour callers rely on, including failure, cancellation, replay or delivery order where relevant. Remove a dependency when the native path meets those promises. Document intentional changes.

### Maintain the current release

Apps and tools we ship ourselves can adopt improvements as soon as the build and deployment environments support them. For published libraries, keep the existing compiler minimum when the chosen implementation supports it. Raise it when the improvement justifies the upgrade. Avoid parallel implementations solely to support older compilers.

Publish the minimum tested toolchain for each release. Keep patch releases compatible. A feature release may raise the tools minimum. Document the reason and identify the last compatible release. Once the public API is stable, reserve breaking API changes for major releases.

Actively maintain the latest release line. Keep historical tags available. Decide whether to backport a fix case by case, with no guarantee of fixes for older lines.

**Release check** · Copy the published installation instructions into a small consumer. Resolve and build it from scratch with the declared minimum and current toolchains. Check which version it selected. See [Can an older compiler still get a fix?](Research/ToolchainSupport.md) for a case where another dependency changes the answer.

## 2. Write the call site first

Follow the [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/). Sketch the everyday call, its failure path and, for shared state, a second caller. Read each aloud. Use names from the problem domain and argument labels that explain the relationship between values.

For a document store, the three expressions below make different promises.

| Call site | Contract |
| --- | --- |
| `store.cachedDocument(for: id)` | Inspects a local snapshot. Absence is expected. |
| `try await store.fetchDocument(for: id)` | Performs a request and returns its result or an error. |
| `store.changes(for: id)` | Creates a subscription whose start and end are documented. |

- Use a property for a fact. Make I/O, subscription to external resources, and significant work visible in the API.
- Use a verb for a command. If a method starts work and returns early, make that clear in its name and documentation.
- Use `UpperCamelCase` for types and protocols, and `lowerCamelCase` for functions, properties, parameters and enum cases. Use the domain's conventional initialisms consistently, as in `documentID` and `urlRequest`.
- Name a Boolean so the condition reads as a statement. A caller can understand `if session.canResume` without opening its implementation.
- Name values for their meaning to the caller. `report.progress` tells the reader more than `report.progress.value.value`.
- Keep the public surface small. Expose the operations users need and protect invariants with access control. A `let` reference to a mutable class still permits mutation through its public members.
- Use `@discardableResult` when ignoring the result is a supported use case. A caller who ignores it must still have a way to understand and control any work that continues.

For public APIs, document effects and guarantees the signature cannot express. Include what success means, what can fail, which actor owns the work, and what cancellation does. Provide a short executable example for the least obvious contract.

### Reconsider the whole library design

**House style** · For a new library or a substantial revision, start with the calls you would choose in current Swift if no previous API existed. Which promises matter to callers? Could native Swift already meet them? Consider changing the public interface, replacing the implementation or removing the need for a separate library. Judge each choice independently.

Try the strongest alternative alongside the current approach in a separate client. Check the behaviour that could change the decision and measure costs that matter to users. If a macro could help, compare its expansion with the Swift you would write by hand. Look at a mistake a caller might make, the diagnostic they get and the build dependencies they inherit.

Recommend the design you would want to maintain. Then weigh the cost of getting existing callers there under the [release policy](#maintain-the-current-release). A small fix can still be the right change for this release.

## 3. Model the facts the caller needs

**House style** · Use values for independent snapshots. Give live resources stable identity for as long as their references remain meaningful. Put coordinated mutations behind the owner that can enforce the invariant.

Consider a report that can be refreshed while the last successful result remains visible. A failed refresh and a report that has never loaded are different situations.

```swift
struct Report: Sendable, Equatable {
  let rowCount: Int
}

enum ReportState: Sendable, Equatable {
  case idle
  case loading(previous: Report?)
  case ready(Report)
  case failed(previous: Report?, message: String)

  var visibleReport: Report? {
    switch self {
    case .idle:
      nil
    case .loading(let previous), .failed(let previous, _):
      previous
    case .ready(let report):
      report
    }
  }
}
```

Here `visibleReport` is derived. There is no second stored property to update when a refresh starts or fails. The message belongs to this display state. Preserve the underlying error wherever callers still need to distinguish failures.

Use an enum when conditions are mutually exclusive. Keep independent facts independent. A saved account, network reachability and a usable session can all change separately. A single `isConnected` cannot explain them.

For a live resource, test both the identifier and the reference when clients can retain the object. Adding another item to a collection should leave existing subscriptions attached to the right instance. If an object expires, define how callers learn that and how they obtain its replacement. Capture the item or attempt a button acts on when you build the button. Check that identity at the point of mutation. A delayed [Leave action from an old screen](Examples/PrintStudio/Tests/PrintStudioTests/PressDeskTests.swift) must carry the ticket it showed, even if the same person has joined again. Decide whether a stale command should report that nothing changed or throw an error the caller can act on.

## 4. Keep failure local and explicit

Use `nil` for an ordinary missing value. Throw when an operation cannot deliver the result it promised. If a file is optional, a missing file may be normal. A permissions failure still deserves its own path.

### Choose the error the caller needs

**House style** · Prefer [typed throws](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0413-typed-throws.md#when-to-use-typed-throws) when callers benefit from handling a stable set of failures exhaustively. Preserve the error type when forwarding it. Use ordinary `throws` when failures are open-ended or preserving the original errors matters more than exhaustive handling.

For example, a CSV parser can use `throws(CSVError)` so an exhaustive switch over the error has to cover both a missing column and a malformed row. An importer that reads a file and parses it can use `async throws` to pass through filesystem errors, `CSVError` and cancellation. Callers can still catch a specific `CSVError`, but they need a fallback or a way to propagate other errors.

- Combine failures when the caller has a distinct response to each one. An importer could expose `throws(ImportError)` with cases `.file(FileError)`, `.csv(CSVError)` and `.cancelled`. Adding a case later can break a client's exhaustive switch. [Check a consumer before release](#maintain-the-current-release).
- Translate once where recovery changes. If several underlying failures all mean reconnect, expose one reason and keep the original cause for diagnostics.
- Decide how cancellation reaches the caller. In Swift 6.4, `try Task.checkCancellation()` cannot propagate directly through `throws(ImportError)`. Use ordinary `throws` to pass through `CancellationError`, or check `guard !Task.isCancelled else { throw .cancelled }` when the operation promises a typed cancellation case. Handle cancellation thrown by awaited calls too.

### Guard success and handle failure in place

**House style** · Keep success in the main body of the function. Propagate errors with `try` or `try await` until a caller can act. When the next step needs the value, attempt the operation, arrange any cleanup and prefer a guard that handles failure and exits. Keep the actual error available inside the guard. The caller can await recovery, return, continue a loop or throw. Each successful step should leave its value ready for the next line at the same indentation.

One useful question is whether two failures would lead to different actions. A download and a decode can live in one throwing function when the caller offers the same retry for either failure. When a missing account leads to an invitation and an unavailable directory calls for retry, keep those decisions separate.

Here a directory actor declares `func lookup(_ email: String) throws(Problem) -> Account?`. A screen tracks how many lookups are active. Use [Swift 6.4’s async Result](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0530-async-result-support.md) with a typed closure so a new case prompts a decision in `recover`.

```swift
activeLookups += 1
let result = await Result { () async throws(Directory.Problem) in
  try await directory.lookup(email)
}
defer { activeLookups -= 1 }

guard !Task.isCancelled else { return }
guard case .success(let match) = result else {
  if case .failure(let error) = result {
    recover(error)
  }
  return
}

guard let account = match else {
  offerInvitation(email)
  return
}
open(account)
```

The first guard after cancellation establishes success. The inner pattern binds the typed error for recovery. Switch exhaustively in `recover(_ error: Directory.Problem)`. The final guard handles a successful lookup that found no account. `try?` would collapse that result and a failure into the same `nil`.

Register `defer` before the first exit it must cover. Here the attempt always returns an outcome, so cleanup covers failure, cancellation, absence and success. If a direct `try` can throw out of the scope, register cleanup **before** that call. In Swift 6.4 an async function can also [await cleanup in a defer](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0493-defer-async.md).

For an open-ended throwing operation, [MightFail](https://github.com/might-fail/swift-might-fail) gives the failure branch direct access to the error. For example, a file read can fail in several ways that the screen reports together.

```swift
let (error, contents) = await mightFail { try await files.read(url) }
guard !Task.isCancelled else { return }
guard let contents else {
  if error is CancellationError { return }
  report(error)
  return
}
display(contents)
```

This screen stays quiet if its task was cancelled or if the [operation threw `CancellationError`](Examples/BackupState.swift). A dependency can throw that error while the caller’s task is still active. A cancelled task can also receive a value from a dependency that finished anyway.

Keep helpers optional for clients. Read the tuple’s `any Error` only on failure. Success carries a placeholder. For a `Void` operation, use `let (error, _, success) = …` followed by `guard success else { … }`.

A short `do/catch` can also assign a `let` and exit on failure. If a helper’s `@Sendable` closure rejects a [plain function argument](Swift/ProtocolsAndDependencies.md#if-i-only-need-one-function-give-me-the-function), try native `Result` before requiring every caller to change.

If the operation returns `Account?`, MightFail’s result is `Account??`. A successful miss is `.some(nil)`, so `match ?? cachedAccount` skips the fallback. First use `guard let match else { … }` to handle failure. Then `match ?? cachedAccount` applies to the lookup itself. Checking `success` alone leaves both optional layers in place.

If every outcome is the last action, a single exhaustive decision can be clearer. Here the caller already has a typed result and has checked cancellation.

```swift
switch result {
case .success(.some(let account)): actions.append(.open(account))
case .success(.none): actions.append(.invite(email))
case .failure(let error): recover(error)
}
```

The [runnable comparison](Examples/LocalFailure.swift) exercises the same lookup and recovery in each version. Compare the call sites and where the specific error type survives. [Run the optional version](Examples/CheckMightFail.sh) to include the tuple.

- Preserve errors until a caller can decide whether to retry, explain, log, or stop. Use `try?` only when all failures really mean the same thing as absence.
- Give cancellation its own behaviour. Avoid turning a cancelled request into an alert or an automatic retry. In a throwing API, propagate cancellation unless the contract specifies a different outcome.
- Use `Result` when an outcome itself needs to be stored or passed as a value. A throwing function is usually simpler for one immediate result.
- Reserve traps for programmer errors with a stated invariant. Validate external input, persisted data, and incoming bytes before using them.

## 5. Separate state, events and operations

Before choosing an API, decide what someone who arrives late should receive and whether the source can wait for the reader.

| Consumer | What matters | Starting point |
| --- | --- | --- |
| A status display | The latest coherent value | A property, observable when needed |
| A workflow reacting to current conditions | An initial evaluation and later consistent snapshots | `Observations { ... }` |
| A parser or file writer that controls when to read | Every chunk in order | Iterate the source directly with `for await` or `for try await`. Await each step in the loop. |
| A recorder of live callbacks that cannot wait | Each occurrence, including duplicates, or a visible gap | An event source with explicit buffering and overflow behaviour |
| A caller doing one piece of work | One outcome with a defined completion point | A function, often `async throws` |

A subscriber arriving after a reading of 60 might want to display 60 immediately. Counting that replay as another sample would corrupt a recording. Equally, two real samples of 60 are two events even if the display stays the same.

**Publish a state someone can act on.** If an upload attempt fails and you’ve already decided to retry, publish `.retrying`. Publishing `.failed` first can make a reader stop listening. Record the failed attempt separately if its reason matters. [Why keeping only the newest update can still surprise you](Research/ReadingState.md#what-can-a-reader-act-on)

### Observable state

[Observation ships with Swift](https://github.com/swiftlang/swift/blob/swift-6.4.0-RELEASE/stdlib/public/Observation/Sources/Observation/CMakeLists.txt#L13-L40). A command-line program or server can observe a model without a UI framework. `@Observable` tracks property accesses. Synchronization still belongs to the model's owner.

Suppose several import objects share one isolation domain. A global actor lets them coordinate mutations without depending on the main actor. The [Apple guide](APPLE.md#example-of-a-background-owner-and-a-ui-reader) uses this same model in a SwiftUI screen. Check [runtime availability](APPLE.md#1-check-the-oldest-runtime-you-support) before using `Observations`.

```swift
import Observation

@globalActor
actor ImportDomain {
  static let shared = ImportDomain()
}

struct ImportSnapshot: Equatable, Sendable {
  enum Outcome: CaseIterable, Sendable {
    case succeeded, failed, cancelled
  }

  var completed = 0
  var outcome: Outcome?
}

@ImportDomain
@Observable
final class ImportProgress {
  private(set) var status = ImportSnapshot()

  func recordBatch(size: Int) {
    guard status.outcome == nil, size > 0 else { return }
    status.completed += size
  }

  func finish(_ outcome: ImportSnapshot.Outcome) {
    guard status.outcome == nil else { return }
    status.outcome = outcome
  }

  func snapshots() -> Observations<ImportSnapshot, Never> {
    Observations.untilFinished { [weak self] in
      guard let self, self.status.outcome == nil else { return .finish }
      return .next(self.status)
    }
  }
}
```

[Transactional observation](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0475-observed.md) evaluates on first demand. Several changes can produce one snapshot, and the sequence can end before delivering the last count. When the import finishes, read `await progress.status` to get the final count and outcome together. [Run all three outcomes with a late reader](Examples/ImportProgress.swift).

Cancel the reader’s task when it leaves early. Check cancellation before treating the end as completion. The weak capture helps when the closure runs again. Releasing the owner alone may leave a waiting reader asleep.

Swift 6.4 supports observable classes isolated to a global actor. The macro cannot be applied directly to an `actor` declaration. A plain actor can expose a `Sendable` snapshot or an explicit sequence.

**House style** · When reading mutable state across actors, await one coherent snapshot from the owner. Read directly when already on the owner's actor. If several fields must agree, return them together. A snapshot can age before the caller acts on it, so the owner checks any preconditions again when handling a command.

Choose the return type separately from how the caller obtains the value. In the [backup example](Examples/BackupState.swift), `await backup.status` returns a `BackupStatus` even before the first file is copied. Zero completed copies is a real count. A failed copy publishes failure and propagates the original error. If the copy throws `CancellationError`, the backup publishes `.stopped` and rethrows it. Setting the worker’s cancellation flag alone leaves this file operation free to finish. In this example, call `requestStop()` to prevent future approvals. A file already approved can still finish.

A sensor's `await sensor.latestReading` might return `Reading?` because no sample has arrived. That read can return `nil` immediately. If the caller needs to wait for a reading, offer a distinct operation and define what happens if the source stops or the caller cancels.

Add a separately synchronized read only when a caller genuinely needs an immediate answer. In the backup example, a [synchronous file manager callback](https://developer.apple.com/documentation/foundation/filemanagerdelegate/filemanager%28_%3Ashouldcopyitemat%3Ato%3A%29) needs a decision before it can proceed. A small lock protects just the permission to start another copy. If the app controls the whole loop, it can ask the actor before each file and omit that lock.

When a type supports tracked and untracked reads, let the caller choose explicitly. For example, `status.tracked` can register for changes and `status.current` can take an untracked snapshot on any actor. If the getter chooses based on the caller's isolation, moving the read into a helper can silently change whether the caller receives updates.

Read a synchronized snapshot once per decision. Two correct reads can combine into an answer the worker never published, even without an `await` between them. An observer that should let its source go away can capture the updates directly. Check whether its task, callbacks or last value still hold the owner. [See both mistakes in a small example](Research/ReadingState.md).

### Events

**House style** · Preserve the information the source promises. Let each consumer decide what it can discard. Choose replay and overflow behaviour per API. A consumer can filter or combine events, but it cannot recover a reading the source silently dropped.

For example, a sensor can publish individual readings. A display can keep just the latest reading while a recorder keeps every sample, including duplicates. Expose a separate current value when the source owns that fact and a new caller needs it before the next event. Otherwise, the display can derive its own state.

When every element matters, let the producer wait if it can. For example, a file importer can [await each write before requesting more input](Swift/ValuesAndFunctions.md#await-the-next-element).

```swift
for try await chunk in chunks {
  try await save(chunk)
}
try Task.checkCancellation()
```

Some sequences return `nil` when their reader is cancelled. Check cancellation before reporting a complete file. If the protocol promises a length or an end marker, validate that too.

The loop controls when it asks for the next chunk. Check what drives the source. A callback can keep filling a buffer while `save` is suspended, even if the adapter exposes an `AsyncSequence`. If the source has durable history, let a reader catch up from its last saved position. When a gap cannot be recovered, report it to the affected reader.

Define these behaviours for every public stream. A short paragraph usually suffices.

1. **Start and replay.** Does registration happen at creation or first iteration? Is a previous value included? How can the caller subscribe before triggering an operation? If you promise a snapshot and every later change, capture it and register the listener in one actor turn or replay from a known position. [Two separate calls can miss an update](Examples/CurrentAndChanges.swift).
2. **Audience and order.** Do readers compete for work or each receive every event? Which order is guaranteed, and across which producers? If a delayed reader needs the original session, sequence number or timestamp, capture it with the event. The current session may already have changed.
3. **Capacity.** What happens when the reader falls behind? Decide whether the producer can wait, data may be dropped, or a slow subscriber should fail. A bounded `AsyncStream` buffer can drop values. [Size it for a realistic stall](Research/CallbacksAndQueues.md#finish-a-recording-without-losing-the-last-reading). Inspect the result of `yield` when loss matters.
4. **End.** Define completion, failure, cancellation, and what happens to buffered values. Explain who stops the underlying source and whether another listener can keep using it.

A separate subscription per observer can support independent listeners. Sharing a single [AsyncStream](https://developer.apple.com/documentation/swift/asyncstream) instance does not provide a broadcast guarantee. Breaking a loop can leave a retained stream alive. Give the owner an explicit shutdown operation when prompt release matters.

#### Capture each reading before the callback returns

A sensor reuses one object to report 72, then 73. Saving the object twice and reading it later gives `[73, 73]`. Capture each value immediately. When order matters, feed one reader in source order and let it finish saving accepted readings before closing the recording.

If you're tempted to start a task per callback, see [how independent tasks can reorder readings](Research/CallbacksAndQueues.md#keep-readings-in-order). [Run the comparison](Examples/OrderedCallbacks.swift) to check snapshots, duplicates and overflow.

### Operations

**House style** · When the caller owns the work, return the final result directly. Keep progress optional. A thirty-second export can have the same call site as a fast one. With `let file = try await export(report)`, success means the caller can open the file.

Where [Foundation's progress APIs](https://github.com/swiftlang/swift-foundation/blob/main/Proposals/0023-progress-manager.md#reporting-progress-using-subprogress) are available, use them directly. The same function can accept `subprogress: consuming Subprogress? = nil`. The caller decides how much of the overall work belongs to this operation. The export decides how to count its own steps.

```swift
let progress = ProgressManager(totalCount: 1)
let file = try await export(report, subprogress: progress.subprogress(assigningCount: 1))
```

Use the result to decide whether the operation succeeded. Test a failure after the last page is encoded. The progress bar can reach 100% even if saving the file fails.

Name the step that actually finished. If `try await save(document)` returns as soon as a queue accepts the request, the caller might close the document before the write succeeds. Call that step `enqueueSave(document)`. Show how a caller can wait for the write and handle a failure.

A service can save and then lose its reply. When it changes what a caller should do next, [distinguish an unconfirmed save from a refusal](Research/ReviewedEdits.md#what-did-the-reply-prove).

Return a job when callers need to manage work with its own [identity or lifetime](#7-give-work-an-owner-and-an-end). For example, `let job = try await startExport(report)` can mean a queue accepted the export. Let a caller retrieve the outcome even if the job finished before it started waiting. Specify who can cancel the work and what happens when one caller stops waiting.

## 6. Choose isolation and concurrency separately

Start with the owner of mutable data. Then decide which work can usefully overlap. Moving work off the main actor and running multiple jobs in parallel are different decisions.

| Need | Good starting point |
| --- | --- |
| Pure transformation of a small value | A synchronous function with no actor dependency |
| One shared mutable resource | An actor or the resource's existing isolation domain |
| Callbacks need to stay in order or share state with commands | [Do I need a serial queue or a custom executor?](Research/CallbacksAndQueues.md) compares an ordered stream, a regular actor and an actor on a Dispatch queue. |
| An invariant spanning several related objects | One owner, possibly a shared global actor |
| A short synchronous critical section | A scoped synchronization primitive such as `Mutex`, where supported |
| Independent CPU-heavy computation | An explicit `@concurrent` async function with transferable inputs and outputs |
| Each step must finish before the next begins | A [loop with an awaited operation](Swift/ValuesAndFunctions.md#loops-and-asynchronous-work). Use `for await` when obtaining the next element is itself asynchronous. |
| A fixed number of independent async operations | `async let` with an enclosing scope that waits for the results |
| A variable number of independent operations | A task group with a limit chosen for the resource |

### Protect the whole operation

- Keep read, decision and mutation together when they form one change. Locking a getter and a setter individually can still lose an increment. Keep lock scopes short. Avoid suspension and calls to arbitrary client code while holding a lock.
- If an edit depends on what someone saw, [carry that condition to the writer](Research/ReviewedEdits.md). Make `basedOn` required in `Edit(value: 12, basedOn: original.revision)`. The store checks the revision as part of the update. If it’s stale or an older client omitted it, ask for a new decision. A background refresh can’t make that decision for the user.
- An actor can process other work while a method is suspended. After `await`, recheck the assumptions that matter. If only the latest submission counts, give each one an identity when the caller submits it. Check that identity immediately before publishing success, failure or a change to the loading state. [Submit the same search twice](Examples/LatestSearch.swift) to see why comparing query text is insufficient.
- Pass immutable, `Sendable` values across boundaries where possible. Keep framework references in the domain that owns them. Avoid `@unchecked Sendable`, `nonisolated(unsafe)`, and blanket `@preconcurrency` imports as diagnostic fixes. Document the actual synchronization guarantee if an interoperability boundary needs an exception.
- Actors serialize access to their isolated state. They do not promise a dedicated thread or first-in, first-out execution of independently scheduled tasks. When order matters, preserve it at the source and test it.

### Spend concurrency where it helps

**House style** · Start with Swift's scheduler and inherited task priority. Express independent work with structured concurrency. Change scheduling or limit the work in flight when a resource constraint or measurements justify it. Check both how quickly the work finishes and how responsive the rest of the system stays.

For new packages, keep the [Swift 6.4 package template's](https://github.com/swiftlang/swift-package-manager/blob/swift-6.4.0-RELEASE/Sources/Workspace/InitPackage.swift#L420-L442) `ApproachableConcurrency` setting. It [includes](https://github.com/swiftlang/swift/blob/swift-6.4.0-RELEASE/lib/Frontend/CompilerInvocation.cpp#L1009-L1016) `NonisolatedNonsendingByDefault`. Ordinary nonisolated async functions then stay on the caller's actor when there is one. [Default actor isolation](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0466-control-default-actor-isolation.md) is a separate choice.

`async` permits suspension. While a task is suspended it frees its executor for other work. The synchronous work before and after a suspension still runs somewhere. A `Task { ... }` can inherit the enclosing actor. Wrapping a slow computation in one can still block the UI.

With a large batch already in memory, an application could move expensive validation off the caller’s actor while keeping the caller’s cancellation.

```swift
@concurrent
func invalidRowCount(in rows: [String]) async throws -> Int {
  var count = 0
  for (index, row) in rows.enumerated() {
    if index.isMultiple(of: 1_024) {
      try Task.checkCancellation()
    }
    if row.allSatisfy({ $0.isWhitespace }) {
      count += 1
    }
  }
  return count
}
```

Here `@concurrent` switches execution off the calling actor. The same task continues on a concurrent executor. With Swift’s defaults other tasks share that capacity. There is no reserved thread or core. Bound the number of large batches running together if they delay other work. For a few rows, a synchronous helper may be cheaper. Measure the actual workload. Do not block a cooperative executor waiting for a semaphore, synchronous I/O, or another task to complete.

Choose an explicit [task priority](https://developer.apple.com/documentation/swift/taskpriority) when the urgency differs from the caller's. A user opening a document may trigger indexing that can wait. Giving the indexing task a lower priority still leaves its actor isolation unchanged. If a higher-priority task awaits its value, Swift can raise its effective priority.

See [a complete SwiftPM manifest](Examples/PrintStudio/Package.swift) using `.enableUpcomingFeature("ApproachableConcurrency")` in the library, caller and tests.

For an existing library, review [changes to async isolation](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0461-async-function-isolation.md#source-compatibility) before changing the target settings. The defining module determines how its functions execute. If a public operation promises to leave the caller's actor, mark it `@concurrent` and test it from an actor-isolated client.

## 7. Give work an owner and an end

**House style** · Prefer [structured concurrency](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0304-structured-concurrency.md) when the work belongs to the calling scope. Pass dependencies explicitly where the caller needs control of a clock, storage, transport, or another source of effects.

For a command-line tool, decide what a script can rely on. Keep machine-readable results on standard output, send diagnostics to standard error and document exit statuses. A successful search with no matches and a lookup that failed may require different actions. Keep that policy in the command.

For a task that outlives a function, identify who keeps the handle, how failures are observed, and who cancels it and waits for it to end. Release resources on every exit. Watch for a long-lived task capturing the same object that owns its handle. If the task keeps the object alive, relying on deinitialization alone to cancel the task can leave both alive indefinitely.

- Let a listener cancel its own subscription. End shared work only when the resource's owner or the documented lifetime contract says to.
- Make cancellation cooperative. Check for it during long loops and before publishing results. A cancelled parent still has to wait for structured children to exit.
- For callback bridges, arrange registration before the request can complete. Route success, failure, cancellation, timeout and shutdown through one synchronized decision that takes and clears the pending operation. Resume a [checked continuation](https://developer.apple.com/documentation/swift/checkedcontinuation) exactly once. Handle cancellation before registration and late callbacks after cancellation.
- Distinguish a cancelled wait from a cancelled underlying operation. Releasing a caller does not prove a device, process or server has stopped. Document any later effects.

## 8. Put policy where it belongs

**House style** · Start with the concrete feature. Keep decisions together when a change to one usually requires a change to the others. Make inputs and effects visible so the code is easy to move when you learn more.

### Separate known responsibilities early

Use a module when you can name a responsibility and a dependency the compiler should keep out. A single caller can justify that boundary. Explicit dependencies make it possible to see what the code knows about. A module can still read global state, so review how it gets its inputs.

For a CSV export, the app chooses columns, labels and which records to include. A `CSV` module owns quoting, escaping and record boundaries. It can expose ordinary functions such as `CSV.encode(rows)` without importing the app. Test the split by imagining two changes. Renaming a column should leave the encoder alone. Fixing quoted newlines should leave the choice of columns alone.

Independence and state are separate questions. A pure function deciding whether an order qualifies for a refund can be specific to one product. A streaming CSV parser can hold state across chunks and still be independent of every product that uses it. Even app-specific rules can deserve a module when, for example, they must work without a UI dependency.

### Let shared behaviour emerge

Keep a concrete API client with its session, endpoint conventions and product-specific errors when they evolve together. It can share request code internally and still return the app's own types. A separate networking library needs a clearer purpose than grouping calls that use the network.

Keep a general database library independent of the product's domain. It can own connections, transactions, parameter binding and row decoding. The app owns the `User` model, its mapping to the schema and the query that selects active users. A generic decoder can construct a caller-supplied type without importing the app.

Look for a rule that would need the same fix everywhere. If several operations must handle rollback identically, extract that transaction behaviour. When real mappings reveal a shared convention, the database library can implement it while each product supplies its own models and mapping details. Check that adding an invoice model requires no changes to the database library.

When a shared helper grows a switch for each caller, put the differing decisions back with those callers and reconsider what they share. Protect current behaviour with tests while refactoring. A small amount of duplication can help reveal which parts actually change together.

### Choose the smallest useful boundary

A file can organize local code. A [Swift module](Swift/ValuesAndFunctions.md#use-swifts-natural-home-for-a-function) can enforce dependency direction and hide internals. In SwiftPM, a new target in the existing package is often enough. Use a separate package when distribution, versioning or build organization benefits from its own manifest. These choices are independent of how general the API is.

The cost to watch is how often a routine feature change forces both sides to renegotiate their interface. If every new endpoint requires a new escape hatch in the networking module, move those decisions closer to the endpoint or bring the code back together.

Prefer native Swift when it meets the behavioural requirements. When adopting a dependency, consider its platform coverage, concurrency guarantees, maintenance and public types that would become part of your API.

Start with ordinary arguments for dependencies. Supply a value, a function or a concrete collaborator according to what the caller needs to control. Introduce a protocol when consumers need a shared capability. [Assemble related features](Swift/ProtocolsAndDependencies.md#assemble-features-where-their-dependencies-live) where their shared resources are created. Pass each feature only what it uses.

## 9. Test the promise a caller relies on

**House style** · Write tests that double as examples. Start with an ordinary use of the API. Name the behaviour, show the call and make the expected outcome obvious. A reader should be able to learn the rule without opening the implementation.

For the [report screen](#3-model-the-facts-the-caller-needs), the question is what stays visible when data is refreshed. The important distinction is whether a report has ever loaded.

```swift
import Testing

@Test func aRefreshKeepsTheLastReportVisibleEvenIfItFails() {
  let saved = Report(rowCount: 42)
  let refreshing = ReportState.loading(previous: saved)
  let failed = ReportState.failed(previous: saved, message: "Offline")

  #expect(refreshing.visibleReport == saved)
  #expect(failed.visibleReport == saved)
}

@Test func aFailedFirstLoadShowsNoReport() {
  let failed = ReportState.failed(previous: nil, message: "Offline")

  #expect(failed.visibleReport == nil)
}
```

Add an edge case when it changes the expected outcome, reproduces a bug or protects against a credible failure with serious consequences. Trying ten row counts or every error message adds little here. Showing another account's saved report would deserve a test even if it required rare timing.

Choose the simplest test that can catch the mistake. A value test covers the display rule above. A UI test earns its place if the screen can still hide that report. Skip checks that merely repeat the implementation or verify a standard library feature in isolation. Strengthen an existing example before adding a redundant one. Use coverage to spot gaps and avoid percentage targets.

Use [Swift Testing](https://github.com/swiftlang/swift-testing) where supported. Give each test its own mutable state. Control time, inputs and callback order. For deferred commands, verify [what actually ran](Research/CallbacksAndQueues.md#can-an-earlier-reply-start-work-on-a-closed-connection) as well as the result the caller received. Exercise real product code and fake only the boundary the test needs to control.

A test for a late reply should fail if the request never starts. In [the search example](Examples/LatestSearch.swift), the lookup records the query, stops the search and then returns a match. Check both that the lookup received the query and that the search stayed idle. Checking only the final screen would also pass if the app skipped the search entirely.

For a stream, require the expected elements to arrive. An assertion inside a loop can pass when the stream ends without producing anything. Check termination when it matters, bound potentially endless waits and use synchronization instead of sleeps. Pick the orderings that affect the promise, such as a cancelled request completing after a new one has started.

**Before merging a code change** · Check formatting, build the affected targets in Debug and run the relevant behavioural tests. Treat compiler warnings in the source and tests we own as errors on the project's selected stable toolchain. Confirm the intended tests ran. Skip a separate build when the test run already built those targets in that configuration.

Require a Release build before merge when the change could behave differently in Release, such as a change to conditional compilation, optimization or linking. Add other checks for specific risks. A public API change deserves a real client build. A navigation change deserves a check of the visible destination.

**Before shipping** · Build the release candidate in its shipping configuration, exercise critical behaviour and verify support claims. If every merge deploys, run these checks on every merge before deployment. See [Which failures should stop a merge?](Research/ContinuousIntegration.md).

## 10. Make code easy to scan

Prefer [inferred local types](Swift/ValuesAndFunctions.md#infer-locals-when-the-expression-tells-the-story) when the expression explains the result. Add type context when it changes behaviour or records a meaningful constraint. Prefer a [direct transformation](Swift/ValuesAndFunctions.md#pick-the-algorithm-before-the-syntax) for a pure mapping or selection. Prefer a [loop](Swift/ValuesAndFunctions.md#loops-and-asynchronous-work) for sequential awaits, ordered effects and explicit control flow.

Keep related changes local, make side effects visible and group code by responsibility. Give important intermediate values names. Start with `let` and use `var` for deliberate changes. Prefer a small named function when several branches or nested closures obscure the sequence of operations. Use comments for decisions, invariants, ownership and workarounds that the code cannot express by itself.

Make the normal path easy to see. Unwrap an optional with `if let` for a local branch or `guard let` when the rest of the scope needs the value. Switch exhaustively on enums you control when a new case should force a decision. Give a fallback real meaning when the API can grow outside your control.

**House style** · Use [`.swift-format`](.swift-format) with two spaces, a 120-column wrap target and at most one consecutive blank line. Preserve intentional line breaks. Give each argument a line when a list wraps. Prefer wrapping parameters before splitting a function's result type. Put `else` and `catch` on their own lines after a closing brace.

Check the configuration into the project root. Use the same Swift toolchain and whole-file formatting in editors and on the command line. Follow the project's existing settings during incremental work. Keep broad reformatting separate from changes to behaviour. See [How do Xcode, other editors and the CLI agree?](Research/Formatting.md) for setup and a comparison you can run.

## Review a change

- Do the names, types and placement of the functions make sense from a caller's perspective?
- Can a pure decision be tested with ordinary values? Does each abstraction own a real responsibility?
- Which change should this module absorb on its own? Which dependency would violate its purpose?
- Can invalid input silently disappear? Does the algorithm do work the caller never uses?
- Can the caller act on the error in its own scope? Do tests distinguish a successful absence, a failure and a cancelled request?
- When iterating, should the next operation wait for the current one? If they overlap, what limits the work in flight?
- Can a caller see the cost and effect of each operation, including what success means?
- If a reader falls behind, can it skip updates, recover them, or tell that it missed something?
- Can a second consumer join and leave without disrupting the first?
- Can an old result overwrite a newer decision after suspension?
- What stops the work, releases the resource and wakes a waiting caller on failure?
- What does this test teach a caller or catch that the others would miss?
- Would the test fail if the request never started or the expected callback never ran?
- Does this change introduce an unnecessary platform, actor or package dependency?

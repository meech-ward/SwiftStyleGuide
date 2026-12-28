# Do I need a serial queue or a custom executor?

[Concurrency guide](../STYLE_GUIDE.md#6-choose-isolation-and-concurrency-separately) · [Event delivery](../STYLE_GUIDE.md#events) · [Apple framework contracts](../APPLE.md#what-needs-to-share-the-callback-queue)

**Start by finding the two pieces of code that must take turns.** If the answer is “save reading 72 before reading 73”, one loop can do that. If the answer is “a framework callback updates the same dictionary my command reads”, both accesses need to follow the same synchronization rules.

An ordered stream controls which value the reader receives next. An actor protects its own state. A shared serial queue lets the actor and an external framework take turns accessing the same resource. One feature can use all three.

| What are you trying to do? | Start here |
| --- | --- |
| Run an expensive calculation away from the UI | [Use `@concurrent` where needed](../STYLE_GUIDE.md#spend-concurrency-where-it-helps). The calculation alone gives you no reason to create a queue. |
| Keep every event in the order the source delivered it | [Capture each value and use one reader](#keep-readings-in-order). |
| Call a framework that owns mutable objects | [Find every access to the live object](#share-a-queue-when-access-must-be-coordinated). |
| Handle slow consumers or a disconnect | [Decide which readings must survive](#finish-a-recording-without-losing-the-last-reading). |
| Check the evidence or reproduce the example | [See the experiments](#what-we-tested). |

## Keep readings in order

A sensor reports 72, then 73, using the same mutable `Sample` object. The recorder is busy until both callbacks have returned.

| During each callback | What can happen later |
| --- | --- |
| Keep a reference to `sample` | Both references point to the object whose value is now 73. |
| Copy `sample.value`, then start a separate task to save it | You have both values. The task handling 73 can reach the recorder first. |
| Copy `sample.value` directly into one ordered stream | One reader can save 72, wait for that save to finish, then save 73. |

This code can compile, protect the recorder from data races and still reorder the readings.

```swift
func didUpdate(_ sample: Sample) {
  let value = sample.value
  Task { await recorder.append(value) }
}
```

[An actor](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0306-actors.md#actor-isolation) gives one piece of code at a time access to its isolated state. The two tasks schedule their calls independently. Once the second one arrives first, the actor has no way to infer the original order from the temperatures alone.

For one serial producer, submit the value before returning from the callback. This recorder keeps the oldest buffered readings and reports a gap when a new reading arrives at a full buffer. The capacity of two makes the example easy to test.

```swift
let (readings, continuation) = AsyncThrowingStream<Int, any Error>.makeStream(
  bufferingPolicy: .bufferingOldest(2)
)

func didUpdate(_ sample: Sample) {
  if case .dropped = continuation.yield(sample.value) {
    continuation.finish(throwing: RecordingError.overflow)
  }
}
```

One consumer owns the sequence of saves.

```swift
for try await value in readings {
  await recorder.append(value)
}
try Task.checkCancellation()
```

A cancelled reader can reach the end of the loop normally. Check cancellation before declaring the recording complete. The [runnable comparison](../Examples/OrderedCallbacks.swift) checks cancellation separately from overflow.

This preserves order if each append completes the promised work before returning. If multiple producers call `yield` concurrently, define the order at the source. A device sequence number can help detect a missing or late reading. The stream cannot reconstruct an order it never received.

## Share a queue when access must be coordinated

Suppose a framework's discovery callback inserts a device into a dictionary. At the same time, your app calls `connect(id)`, which looks up that device. An actor around `connect` alone leaves the callback free to change the dictionary during the lookup.

**A small adapter can own the live objects.** Keep dictionary access, framework commands and callbacks on the permitted queue. Hand identifiers and byte snapshots to a regular Swift actor. This keeps a file writer or parser independent of the framework.

**The session actor can share the framework's serial queue.** This can simplify a session with many commands that all need those live objects. An executor runs the actor's jobs. Swift lets an actor [choose its serial executor](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0392-custom-actor-executors.md). On supported Apple platforms, a Dispatch serial queue can serve that role.

```swift
import Dispatch

actor Session {
  nonisolated let queue = DispatchSerialQueue(label: "device.session")

  nonisolated var unownedExecutor: UnownedSerialExecutor {
    queue.asUnownedSerialExecutor()
  }
}
```

Pass that same session's `queue` to the framework when registering callbacks. Two queues with the same label are still separate. A command submitted to the queue waits for a running callback to return. A long stretch of synchronous work in the command also delays the next callback. When the command suspends to wait for a reply, the queue can run the callback that delivers it.

The queue controls where work executes. An incoming delegate method still needs a safe way to access the actor. [`assumeIsolated`](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0424-custom-isolation-checking-for-serialexecutor.md) checks that the caller is already on the right executor and can trap if the runtime cannot verify it. Test that check on the oldest supported runtime. Use an ordered handoff when the callback context is uncertain.

**These approaches combine.** A Bluetooth session can use one queue for its device cache and commands, then send snapshots to an independent recorder. A high event rate alone tells you little about who needs access to the cache. Check the [individual framework's rules](../APPLE.md#what-needs-to-share-the-callback-queue) before choosing.

### Can an earlier reply start work on a closed connection?

Yes. A callback can arrive on the right queue and still wait in a buffer. Suppose two logical channels share a socket. Both have received an answer and each has another command waiting. The socket announces a close. Applying the first answer may call an observer that reads the second channel and drains its buffered answer too.

When closure revokes permission to send, record that fact for the whole connection before invoking any observers. Keep earlier accepted answers. Check permission again whenever a queued command is about to start. A reply captured after closure cannot complete work on the retired session. If the same endpoint reconnects, identify which session a result belongs to.

In the [small replay](../Examples/DeferredCommands.swift), every policy delivers 41 and 42. Waiting for cleanup sends two extra commands. Stopping one channel at a time sends one extra command. Closing both at the point the transport reports the loss sends neither. To compare them, compile the example from the `Examples` directory.

~~~sh
work=$(mktemp -d)
swiftc -parse-as-library DeferredCommands.swift -o "$work/commands"
"$work/commands"
~~~

This example fixes the order of calls on one owner. If callbacks and submissions really run concurrently, serialize the decision and submission with the close. A check on one thread followed by a later send on another leaves a gap. Test both the caller's result and the operations actually sent to the adapter.

### Can a task give me the same guarantee?

- [`@concurrent`](../STYLE_GUIDE.md#spend-concurrency-where-it-helps) lets an async function leave the caller's actor. It neither orders separate calls nor creates a task.
- [`Task.immediate`](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0472-task-start-synchronously-on-caller-context.md) can start work inline until it actually suspends. [Explicitly isolated tasks](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0431-isolated-any-functions.md#adoption-in-task-creation-routines) can have ordered starts on a first-in, first-out executor.
- **Completion order is a separate promise.** Even on a shared serial queue, [an actor can take other work during suspension](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0306-actors.md#actor-reentrancy). If saving 72 suspends, a separate task can save 73 first. The single loop above waits before beginning the next save.

## Finish a recording without losing the last reading

Imagine that the sensor disconnects immediately after the second callback. Both readings have entered the stream. Neither has reached the file.

1. The source stops accepting new readings and calls `continuation.finish()`.
2. The reader keeps iterating. [A finished stream](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0314-async-stream.md#finishing-the-stream) delivers buffered values before reporting its end or error.
3. The reader closes the file after the last append. An independent connection observer can already show “Disconnected” while the file is still being written.

If the user cancels the reader, decide what to do with a partial recording. Cancellation can cut the drain short. If the source outpaces the writer, a bounded buffer limits memory but cannot slow a producer that never waits. A display might keep only the latest reading. A recorder that needs every reading must either keep up, recover missing values or report that the recording is incomplete.

Size a buffer for the burst the reader has to survive. A source sending 20 readings per second can add 40 readings while a writer stalls for two seconds. Allow for entries already queued, bursts and the time it takes to catch up. If a writer consistently saves 15 per second, a bigger buffer only delays the gap. Say whether a reader drains accepted values before learning about overflow. If the app must stop recording immediately, notify the owner when the producer first detects loss.

## What we tested

[Run the plain Swift comparison](../Examples/OrderedCallbacks.swift) from the guide directory. It needs no device, Apple SDK or third-party dependency.

```sh
work=$(mktemp -d)
swiftc -swift-version 6 -parse-as-library Examples/OrderedCallbacks.swift -o "$work/check" && "$work/check"
```

[CurrentAndChanges.swift](../Examples/CurrentAndChanges.swift) puts a reading of 41 between a snapshot of 40 and a separate subscription. That reader sees 40 and 42. An actor that takes the snapshot and registers its listener without suspending delivers 40, 41 and 42. The reader drains both updates during session B. Only the value captured with each reading tells it that 41 came from session A.

On Swift 6.4 for macOS and Linux, the late reads produced `[73, 73]`. The ordered reader saved `[72, 73]` and preserved duplicates in `[72, 72, 73]`. With one slot and a delayed reader, it saved `[72]` and received an overflow error.

**Controlled schedules on macOS 26.7.3, Swift 6.4.** A separate experiment used an in-memory Bluetooth characteristic and a serial Dispatch queue. We forced each sequence 100 times in both debug and optimized builds. These results show what can happen under the specified timing. They give no estimate of how often it happens in production.

| What we controlled | What we observed |
| --- | --- |
| Held a callback open while requesting two commands | A separate actor entered during the callback. The actor sharing its queue waited until the callback returned. |
| Paused the first save before it committed on the queue-backed actor | A second operation saved 73 before the first saved 72. |
| Closed the recorder before it processed its two snapshots | It saved neither. Letting the reader finish first saved both. |

**Earlier hardware check.** A Mac and an ESP32-S3 exchanged 20 numbered packets. The original listener received 20 entries beginning with `1, 1, 2` where the expected start was `0, 1, 2`. The revised implementation received 0 through 19. Several details changed together, so the run cannot establish which executor to choose. It does show why a test should compare the full sequence, including legitimate duplicates.

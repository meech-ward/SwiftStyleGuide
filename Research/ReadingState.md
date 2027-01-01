# Reading state that another task can change

[Run the Swift example](../Examples/README.md#try-one-decision-in-isolation) with Swift 6.4 and a runtime that provides Synchronization. It uses only the standard library and Synchronization.

## How can two correct reads produce the wrong answer?

An importer reports cumulative counts once per batch. The first batch has one accepted and one rejected row. The second brings each count to two.

~~~swift
let processed = progress.current.accepted + progress.current.rejected
~~~

If the second batch arrives between those reads, the result is three. The only totals the importer published were two and four. A worker can publish while the caller is running synchronous code. Each [critical section](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0433-mutex.md) protects its own read.

~~~swift
let batch = progress.current
let processed = batch.accepted + batch.rejected
~~~

The [source](../Examples/ReadingState.swift) places the second commit explicitly between the reads to make that schedule repeatable. Bind one value when the fields have to agree. Publish them together too. Two separately protected properties still allow a mixed result. Choose payloads whose contents stay fixed after publication. A Sendable reference can provide safe access to an object that keeps changing.

For a command based on a snapshot, have the owner validate the request against its current state. When a resource can be replaced under the same name, pass the identity of the particular instance the caller inspected.

## What can a reader act on?

An upload has three attempts left. The first request fails. You already know you’ll try again. What should a screen that closes on `.failed` see?

| Question | Answer |
| --- | --- |
| What’s the upload doing? | Retrying |
| What happened to the request? | It failed |
| How did the upload end? | We don’t know yet |

Publish `.retrying` once. When the last attempt fails and you’re giving up, publish `.failed`. If anyone needs every failed attempt, deliver those events separately.

Two calls to `yield` in one actor turn are still two publications. [A one-element buffer](https://developer.apple.com/documentation/swift/asyncstream/continuation/bufferingpolicy/bufferingnewest%28_%3A%29) can discard a queued value. It can’t recall one [already delivered to a waiting iterator](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0314-async-stream.md#proposed-solution). [Observations](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0475-observed.md) can combine changes made within one synchronous turn on the model’s actor. An independent reader with direct access to a published snapshot can run between two sends.

## Who keeps the work alive?

Suppose the import owner finishes its update stream when released. A task that captures the owner can keep it alive while waiting for that release.

~~~swift
let follower = Task { [updates = job.updates] in
  for await batch in updates {
    print(batch.processed)
  }
}
~~~

This [capture list](https://docs.swift.org/swift-book/documentation/the-swift-programming-language/automaticreferencecounting/) evaluates the property before creating the task. It helps when the updates can outlive the job independently. Check the stream's closures and payloads too. Capturing a job weakly and then binding it strongly before the loop can keep it alive for the whole wait. Keep the owner deliberately when that's the contract. Give long-lived work a way to finish or cancel.

In the example, the import owner goes away after two of six rows. The single reader drains the last batch and the loop ends normally. Use the operation's return value or an explicit outcome for success. An ended subscription alone tells you that the reader stopped receiving updates.

## When implementing an async sequence

Check [the isolation-aware iterator requirement](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0421-generalize-async-sequence.md) on your oldest supported runtime. Exercise ordinary iteration, a generic consumer and a pull inside an actor-isolated closure. A compiler setting that fixes one call site can leave a different protocol requirement in use elsewhere.

A ready value can return immediately. Repeated ready pulls and expensive work in the loop can occupy an actor. Bound the work per turn when responsiveness matters. [Task.yield()](https://developer.apple.com/documentation/swift/task/yield()) offers other tasks a chance to run. Code that depends on a particular task running next needs an explicit handoff.

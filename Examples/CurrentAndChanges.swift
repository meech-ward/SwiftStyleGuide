// Swift 6.4. Run with bash Examples/CheckExamples.sh from the guide root.
// Two recorders drain a finite input after the active session changes.

private struct Reading: Sendable, Equatable {
  let session: String
  let value: Int
}

private actor Meter {
  private(set) var current = Reading(session: "A", value: 40)
  private var listeners: [AsyncStream<Reading>.Continuation] = []

  func changes() -> AsyncStream<Reading> {
    // This experiment has two listeners and two updates. Both readers stay until finish.
    let (stream, listener) = AsyncStream<Reading>.makeStream()
    listeners.append(listener)
    return stream
  }

  func timeline() -> (initial: Reading, changes: AsyncStream<Reading>) {
    // No suspension between the snapshot and registration.
    (current, changes())
  }

  func receive(_ reading: Reading) {
    current = reading
    for listener in listeners { listener.yield(reading) }
  }

  func finish() {
    for listener in listeners { listener.finish() }
    listeners.removeAll()
  }
}

@main private enum CurrentAndChanges {
  static func main() async {
    let meter = Meter()
    let timeline = await meter.timeline()

    let first = await meter.current
    await meter.receive(Reading(session: "A", value: 41))
    let later = await meter.changes()
    await meter.receive(Reading(session: "B", value: 42))
    await meter.finish()

    var split = [first.value]
    for await reading in later { split.append(reading.value) }

    var together = [timeline.initial]
    for await reading in timeline.changes { together.append(reading) }

    let currentSession = await meter.current.session
    precondition(split == [40, 42])
    precondition(together.map(\.value) == [40, 41, 42])
    precondition(together.map(\.session) == ["A", "A", "B"] && currentSession == "B")
    print("Separate calls", split, "· one registration", together.map(\.value))
    print("Recorded sessions", together.map(\.session), "· current session", currentSession)
  }
}

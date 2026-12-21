// Swift 6.4. From this directory, run
// work=$(mktemp -d)
// swiftc -swift-version 6 -parse-as-library OrderedCallbacks.swift -o "$work/check" && "$work/check"
//
// A sensor reuses one object. A busy recorder starts reading only after the
// sensor stops. This makes the timing repeatable without sleeps or a device.

private final class Sample {
  var value = 0
}

private enum RecordingError: Error {
  case overflow
}

private actor Recorder {
  private(set) var values: [Int] = []

  func append(_ value: Int) {
    values.append(value)
  }
}

@main private enum OrderedCallbacks {
  static func main() async throws {
    try await check([72, 73], capacity: 2, expected: [72, 73])
    try await check([72, 72, 73], capacity: 3, expected: [72, 72, 73])
    try await check([72, 73], capacity: 1, expected: [72], expectOverflow: true)
    await checkCancellation()
  }

  private static func save(_ readings: AsyncThrowingStream<Int, any Error>, to recorder: Recorder) async throws {
    for try await value in readings {
      await recorder.append(value)
    }
    // A cancelled next() can return nil. A partial recording must not look complete.
    try Task.checkCancellation()
  }

  @MainActor private static func checkCancellation() async {
    let (readings, source) = AsyncThrowingStream<Int, any Error>.makeStream()
    defer { source.finish() }
    let reader = Task { @MainActor in
      try await save(readings, to: Recorder())
    }
    reader.cancel()
    guard case .failure(is CancellationError) = await reader.result else {
      fatalError("Cancelled recording looked complete")
    }
    print("Cancelled reader did not report completion")
  }

  static func check(
    _ input: [Int],
    capacity: Int,
    expected: [Int],
    expectOverflow: Bool = false
  ) async throws {
    let (readings, continuation) = AsyncThrowingStream<Int, any Error>.makeStream(
      bufferingPolicy: .bufferingOldest(capacity)
    )

    func didUpdate(_ sample: Sample) {
      if case .dropped = continuation.yield(sample.value) {
        continuation.finish(throwing: RecordingError.overflow)
      }
    }

    let sample = Sample()
    var references: [Sample] = []
    for value in input {
      sample.value = value
      references.append(sample)
      didUpdate(sample)
    }
    continuation.finish()

    // Even on one thread, reading the same object later loses earlier values.
    let late = references.map(\.value)
    precondition(late == Array(repeating: sample.value, count: input.count))

    let recorder = Recorder()
    var overflowed = false
    do {
      try await save(readings, to: recorder)
    }
    catch RecordingError.overflow {
      overflowed = true
    }

    let saved = await recorder.values
    precondition(saved == expected && overflowed == expectOverflow)
    let outcome = overflowed ? "overflow" : "complete"
    print("Input", input, "· read later", late, "· saved", saved, "·", outcome)
  }
}

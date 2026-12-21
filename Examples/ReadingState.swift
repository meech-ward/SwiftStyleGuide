// Swift 6.4. From this directory, run
// work=$(mktemp -d)
// swiftc -swift-version 6 -parse-as-library ReadingState.swift -o "$work/check" && "$work/check"

import Synchronization

private struct Batch: Sendable, Equatable {
  let accepted: Int
  let rejected: Int
  var processed: Int { accepted + rejected }
}

// A deterministic schedule of reads from one producer's status.
private func checkOneDecision() {
  let first = Batch(accepted: 1, rejected: 1)
  let second = Batch(accepted: 2, rejected: 2)
  let storage = Mutex(first)

  let accepted = storage.withLock { $0.accepted }
  storage.withLock { $0 = second }  // A worker commits while the reader is busy.
  let rejected = storage.withLock { $0.rejected }

  let mixed = accepted + rejected
  precondition(mixed != first.processed && mixed != second.processed)

  let snapshot = storage.withLock { $0 }
  precondition(snapshot.processed == second.processed)
  print("Two reads gave \(mixed). Committed totals were \(first.processed) and \(second.processed).")
}

// A single subscriber. The source may disappear before the entire file is read.
private final class Import {
  let updates: AsyncStream<Batch>
  private let continuation: AsyncStream<Batch>.Continuation

  init() {
    (updates, continuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
  }

  func report(_ batch: Batch) { continuation.yield(batch) }
  deinit { continuation.finish() }
}

@MainActor
private func startAndAbandonImport() -> Task<Int, Never> {
  let job = Import()
  let follower = Task { [updates = job.updates] in
    var processed = 0
    for await batch in updates {
      processed = batch.processed
    }
    return processed
  }

  job.report(Batch(accepted: 1, rejected: 1))
  return follower
}

@main private enum ReadingState {
  static func main() async {
    checkOneDecision()
    let processed = await startAndAbandonImport().value
    let expected = 6
    precondition(processed == 2)
    print("Updates ended with \(processed) of \(expected) rows processed.")
  }
}

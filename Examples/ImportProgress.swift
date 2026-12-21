// Swift 6.4. Run with bash Examples/CheckExamples.sh from the guide root.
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

#if canImport(SwiftUI)
  import SwiftUI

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
#endif

@main @MainActor
private enum CheckImport {
  static func main() async {
    for outcome in ImportSnapshot.Outcome.allCases {
      let progress = await ImportProgress()
      await progress.recordBatch(size: 30)
      let snapshots = await progress.snapshots()
      var reader = snapshots.makeAsyncIterator()
      let initial = await reader.next()
      precondition(initial == ImportSnapshot(completed: 30))

      // Let the worker finish before the screen asks for its next value.
      await progress.recordBatch(size: 20)
      await progress.finish(outcome)
      let end = await reader.next()
      let final = await progress.status
      precondition(end == nil && final == ImportSnapshot(completed: 50, outcome: outcome))

      // A new reader can arrive after the import has ended.
      var late = await progress.snapshots().makeAsyncIterator()
      let lateEnd = await late.next()
      let replay = await progress.status
      precondition(lateEnd == nil && replay == final)
      print(final.label)
    }
  }
}

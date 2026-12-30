// Swift 6.4. Run with bash Examples/CheckExamples.sh from the guide root.
import Observation

@MainActor @Observable
final class Search {
  // A retry of the same text is a new submission. Each instance has its own identity.
  final class Request: Identifiable {
    let query: String

    init(_ query: String) { self.query = query }
  }

  enum State {
    case idle
    case loading(Request)
    case matches([String])
    case failed(any Error)
  }

  private(set) var state = State.idle

  var pending: Request? {
    guard case .loading(let request) = state else { return nil }
    return request
  }

  @discardableResult
  func submit(_ query: String) -> Request {
    let request = Request(query)
    state = .loading(request)
    return request
  }

  func stop() {
    if pending != nil { state = .idle }
  }

  func run(_ request: Request, using lookup: (String) async throws -> [String]) async {
    guard pending === request else { return }
    let outcome = await Result {
      try Task.checkCancellation()
      return try await lookup(request.query)
    }

    // Check once for every outcome. Nothing can suspend between this check and the change.
    guard pending === request else { return }
    guard !Task.isCancelled else {
      state = .idle
      return
    }
    state =
      switch outcome {
      case .success(let matches): .matches(matches)
      case .failure(is CancellationError): .idle
      case .failure(let error): .failed(error)
      }
  }
}

#if canImport(SwiftUI)
  import SwiftUI

  @MainActor
  struct SearchScreen: View {
    let lookup: (String) async throws -> [String]
    @State private var query = ""
    @State private var search = Search()

    var body: some View {
      let request = search.pending
      VStack {
        TextField("Search", text: $query)
          .onSubmit { search.submit(query) }
        switch search.state {
        case .idle: EmptyView()
        case .loading: ProgressView()
        case .matches(let names): Text(names.isEmpty ? "No matches" : names.joined(separator: ", "))
        case .failed: Text("Search failed. Try again.")
        }
      }
      .task(id: request?.id) {
        if let request { await search.run(request, using: lookup) }
      }
      .onDisappear { search.stop() }
    }
  }
#endif

@main @MainActor
private enum CheckSearch {
  private enum Problem: Error { case offline }

  static func main() async {
    let search = Search()

    // The supplied lookup controls exactly when a second submission arrives.
    // Neither call is cancelled, so cancellation alone cannot protect the screen.
    let first = search.submit("Ana")
    await search.run(first) { query in
      let retry = search.submit(query)
      await search.run(retry) { _ in [] }
      throw Problem.offline
    }
    guard case .matches(let names) = search.state, names.isEmpty else {
      fatalError("An old error replaced the newer empty result")
    }

    // This time the old reply arrives before the new lookup even starts.
    let previous = search.submit("Ana")
    await search.run(previous) { query in
      search.submit(query)
      return ["Obsolete"]
    }
    guard let current = search.pending, current !== previous else {
      fatalError("An old reply cleared the newer spinner")
    }
    await search.run(current) { _ in ["Ana"] }
    guard case .matches(let matches) = search.state, matches == ["Ana"] else {
      fatalError("The current result should be visible")
    }
    print("Repeated search kept the newer empty result, spinner and matches")

    // Stop without submitting a replacement. The lookup still delivers its reply.
    let stopped = search.submit("Ben")
    var received: String?
    await search.run(stopped) { query in
      received = query
      search.stop()
      return ["Ben"]
    }
    guard received == "Ben" else { fatalError("The lookup never received the search") }
    guard case .idle = search.state else { fatalError("A late reply revived a stopped search") }

    print("A stopped search stayed idle after its reply arrived")
  }
}

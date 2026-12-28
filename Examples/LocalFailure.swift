// Swift 6.4. From this directory, compile with
// work=$(mktemp -d)
// swiftc -swift-version 6 -parse-as-library LocalFailure.swift -o "$work/check" && "$work/check"
// Link MightFail to run the tuple version alongside the dependency-free version.
#if canImport(MightFail)
  import MightFail
#endif

private struct Account: Equatable, Sendable {
  let name: String
}

private actor Directory {
  enum Problem: Error {
    case offline
    case invalidAddress
  }

  func lookup(_ email: String) throws(Problem) -> Account? {
    switch email {
    case "": throw .invalidAddress
    case "offline@example.org": throw .offline
    case "sam@example.org": return Account(name: "Sam")
    default: return nil
    }
  }
}

// Stand-in for a screen or request handler. Each version uses the same directory.
@MainActor private final class Lookup {
  enum Action: Equatable {
    case open(Account)
    case invite(String)
    case retry
    case editAddress
    case unexpected(String)
  }

  private let directory = Directory()
  private(set) var activeLookups = 0
  private(set) var actions: [Action] = []

  #if canImport(MightFail)
    func usingGuard(_ email: String) async {
      activeLookups += 1
      let (error, match) = await mightFail { try await self.directory.lookup(email) }
      defer { activeLookups -= 1 }

      guard !Task.isCancelled else { return }
      guard let match else {
        switch error {
        case Directory.Problem.offline: actions.append(.retry)
        case Directory.Problem.invalidAddress: actions.append(.editAddress)
        default: actions.append(.unexpected(String(describing: error)))
        }
        return
      }
      guard let account = match else {
        actions.append(.invite(email))
        return
      }
      actions.append(.open(account))
    }
  #endif

  func usingResult(_ email: String) async {
    activeLookups += 1
    let result = await Result { () async throws(Directory.Problem) in
      try await directory.lookup(email)
    }
    defer { activeLookups -= 1 }

    guard !Task.isCancelled else { return }
    guard case .success(let match) = result else {
      // Swift needs a second pattern to bind the typed error inside the guard.
      if case .failure(let error) = result {
        recover(error)
      }
      return
    }
    guard let account = match else {
      actions.append(.invite(email))
      return
    }
    actions.append(.open(account))
  }

  // When each outcome is the last action, one switch can express the entire decision.
  func usingSwitch(_ email: String) async {
    activeLookups += 1
    defer { activeLookups -= 1 }

    let result = await Result { () async throws(Directory.Problem) in
      try await directory.lookup(email)
    }
    guard !Task.isCancelled else { return }
    switch result {
    case .success(.some(let account)): actions.append(.open(account))
    case .success(.none): actions.append(.invite(email))
    case .failure(let error): recover(error)
    }
  }

  private func nextAction(for email: String) async throws(Directory.Problem) -> Action {
    guard let account = try await directory.lookup(email) else {
      return .invite(email)
    }
    return .open(account)
  }

  func usingCatch(_ email: String) async {
    activeLookups += 1
    defer { activeLookups -= 1 }

    let action: Action
    do {
      action = try await nextAction(for: email)
    }
    catch {
      guard !Task.isCancelled else { return }
      recover(error)
      return
    }
    guard !Task.isCancelled else { return }
    actions.append(action)
  }

  private func recover(_ error: Directory.Problem) {
    switch error {
    case .offline: actions.append(.retry)
    case .invalidAddress: actions.append(.editAddress)
    }
  }
}

@main @MainActor private enum CheckLocalFailure {
  static func main() async {
    let guarded = Lookup()
    await verify(guarded, using: guarded.usingResult)
    print("Typed Result guard passed")

    let native = Lookup()
    await verify(native, using: native.usingCatch)
    print("Typed catch passed")

    let terminal = Lookup()
    await verify(terminal, using: terminal.usingSwitch)
    print("Terminal switch passed")

    #if canImport(MightFail)
      let paired = Lookup()
      await verify(paired, using: paired.usingGuard)
      print("MightFail guard passed")
    #endif
  }

  static func verify(_ screen: Lookup, using run: @escaping @MainActor (String) async -> Void) async {
    for email in ["sam@example.org", "new@example.org", "offline@example.org", ""] {
      await run(email)
      precondition(screen.activeLookups == 0)
    }

    // A cancelled task must publish neither a successful result nor a failure.
    let cancelled = Task { @MainActor in
      await run("sam@example.org")
      precondition(screen.activeLookups == 0)
      await run("offline@example.org")
      precondition(screen.activeLookups == 0)
    }
    cancelled.cancel()
    await cancelled.value

    precondition(
      screen.actions == [
        .open(Account(name: "Sam")), .invite("new@example.org"), .retry, .editAddress,
      ]
    )
  }
}

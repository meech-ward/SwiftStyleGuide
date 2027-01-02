// Run with bash Examples/CheckExamples.sh. Two windows take turns, so the example needs no timers.
struct Setting: Equatable {
  let value: Int
  let revision: Int
}

struct Edit {
  let value: Int
  let basedOn: Int
}

actor LimitStore {
  private(set) var current = Setting(value: 10, revision: 1)

  enum Conflict: Error { case changed }

  func save(_ edit: Edit) throws(Conflict) -> Setting {
    guard current.revision == edit.basedOn else { throw .changed }
    current = Setting(value: edit.value, revision: current.revision + 1)
    return current
  }
}

@main private enum Demo {
  static func main() async throws {
    let store = LimitStore()
    var shown = await store.current
    let mine = Edit(value: 12, basedOn: shown.revision)

    // A second window saves before mine. A refresh leaves my draft alone.
    let theirs = try await store.save(Edit(value: 9, basedOn: shown.revision))
    shown = await store.current
    precondition(shown == theirs)
    let stale = await Result { () async throws(LimitStore.Conflict) in
      try await store.save(mine)
    }
    guard case .failure(.changed) = stale else { preconditionFailure("A refresh allowed a stale edit") }
    shown = await store.current
    precondition(shown == theirs)
    print("Save refused. Current limit", shown.value, "and draft", mine.value)

    // The user compares 9 with their draft and explicitly chooses 12.
    let reviewed = Edit(value: mine.value, basedOn: shown.revision)
    let receipt = try await store.save(reviewed)
    _ = try await store.save(Edit(value: 8, basedOn: receipt.revision))
    let later = await store.current
    precondition(receipt.value == 12 && later.value == 8)
    print("Saved", receipt.value, "then observed", later.value)

    let afterSuccess = try await readAfterLostReply(otherWindowFirst: false)
    let afterRefusal = try await readAfterLostReply(otherWindowFirst: true)
    precondition(afterSuccess == Setting(value: 12, revision: 2))
    precondition(afterRefusal == afterSuccess)
    print("Both reads showed", afterSuccess.value, "at revision", afterSuccess.revision)
  }

  private static func readAfterLostReply(otherWindowFirst: Bool) async throws -> Setting {
    let store = LimitStore()
    let original = await store.current
    let mine = Edit(value: 12, basedOn: original.revision)
    if otherWindowFirst {
      _ = try await store.save(Edit(value: 12, basedOn: original.revision))
    }

    // Only the test sees this reply. The caller gets a fresh read in either case.
    let reply = await Result { () async throws(LimitStore.Conflict) in
      try await store.save(mine)
    }
    switch reply {
    case .success: precondition(!otherWindowFirst)
    case .failure(.changed): precondition(otherWindowFirst)
    }
    return await store.current
  }
}

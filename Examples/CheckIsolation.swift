// Swift 6.4. The normal build returns a snapshot. Add -D REFERENCE to try
// publishing the actor's mutable reference. See Research/ContinuousIntegration.md.
private final class Draft {
  var title = "Notes"
}

private actor Editor {
  private let draft = Draft()

  #if REFERENCE
    func status() -> Draft { draft }
  #else
    func status() -> String { draft.title }
  #endif
}

@MainActor private func title(from editor: Editor) async -> String {
  let current = await editor.status()
  #if REFERENCE
    return current.title
  #else
    return current
  #endif
}

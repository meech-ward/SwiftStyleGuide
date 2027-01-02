# Is this still the edit I approved?

[Protect the whole operation](../STYLE_GUIDE.md#protect-the-whole-operation) · [Run the example](../Examples/ReviewedEdit.swift)

The limit is 10. I type 12 in one window. You save 9 in another. My screen refreshes. Should Save still replace your 9?

If I can replace any current value, `setLimit(12)` says exactly that. If you expect me to see your change first, keep the version I saw when I started editing.

```swift
let original = await store.current
let mine = Edit(value: 12, basedOn: original.revision)

// You save 9 before I press Save.
_ = try await store.save(Edit(value: 9, basedOn: original.revision))
let receipt = try await store.save(mine)  // throws .changed
```

**What happens to my draft?** Keep 12. Show me that the current limit is 9. If I choose to replace it, send 12 with the revision shown on the comparison screen. Someone might have changed it again. Silently swapping in the latest revision just before Save would let me overwrite a change I never saw.

**Who checks?** Whoever owns the setting. The [example](../Examples/ReviewedEdit.swift) uses one actor. Its check and update run without suspending.

```swift
func save(_ edit: Edit) throws(Conflict) -> Setting {
  guard current.revision == edit.basedOn else { throw .changed }
  current = Setting(value: edit.value, revision: current.revision + 1)
  return current
}
```

If a server owns the setting, the same condition belongs in the server’s update. Checking it locally and then awaiting an unconditional write leaves a gap.

## Which condition matters?

A change to an existing member’s role should fail if the member is gone. Inviting someone is a separate decision.

Use the smallest condition that matters. If I tap + to add one to whatever the count is, send `add(1)`. Your change doesn’t invalidate that request. Sending it twice could still add two.

For a role change, the current role can suffice if changing it away and back is harmless. If removing and inviting the same person again should invalidate my edit, identify the membership I saw. An older client might omit that identity. Looking it up now would let me edit the replacement. Ask me to review it first.

Use a revision when intervening edits matter. Include the identity of the item or session if the counter can restart. Keep sensor readings and other unrelated changes out of the settings revision.

## What did the reply prove?

My save succeeded at 12. A later read says 8. Both can be true. Now suppose we both chose 12 at revision 1. I lose my reply. Can a fresh read tell me whose save succeeded?

| Who saved first? | The reply I missed | What I read next |
| --- | --- | --- |
| I did | Saved | 12 at revision 2 |
| You did | Refused | 12 at revision 2 |

Both screens can say “The limit is now 12.” Neither can tell me who saved it from this reading alone. I can accept the current value and finish without writing again.

What if I still read 10 at revision 1? My request could be on its way. In this store, only one write based on revision 1 can succeed. If I send the same edit again and it’s refused, the first one may have succeeded.

For a purchase I need to look up my order. If the service promises that repeating a request with the same ID and contents cannot place another order, keep both for that retry. Otherwise a second tap could buy the item twice.

Run `bash Examples/CheckExamples.sh`. The [example](../Examples/ReviewedEdit.swift) checks both replies, then compares what the caller can read without them. Try the same check at each service that can lose a reply. If the database saves my order and the server misses that reply, I can receive an error and still have an order. Check what was saved and what I can do next.

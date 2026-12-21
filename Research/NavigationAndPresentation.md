# Who owns navigation and screen state?

[Navigation as application logic](../APPLE.md#treat-navigation-as-application-logic) · [Presentation and SwiftUI storage](../APPLE.md#3-choose-swiftui-storage-by-ownership) · [Work and lifetimes](../STYLE_GUIDE.md#7-give-work-an-owner-and-an-end)

**Start with a user action that crosses screens.** A notification should be able to open a conversation while the inbox is offscreen. The first half of a cancelled swipe should leave navigation exactly as it was. These requirements tell you which state needs a model and how long it needs to live.

Here a **presentation model** is the data and behaviour that decide what a person sees and can do. It can be a small value. A **navigation model** is the part that describes where the person is and what Back will do. A **container** is the SwiftUI view or UIKit controller that arranges screens and handles the movement between them.

## What should Back do?

Imagine three pages ordered Camera, Feed, Chats. The user opens a post, switches to Chats and opens a conversation. What must be true after each action?

| Action | Selected page | Feed history | Chats history |
| --- | --- | --- | --- |
| Open post 7 | Feed | Post 7 | Empty |
| Open conversation 42 from a notification | Chats | Post 7 | Conversation 42 |
| Start swiping toward Feed and cancel | Chats | Post 7 | Conversation 42 |
| Finish switching to Feed | Feed | Post 7 | Conversation 42 |
| Switch back to Chats | Chats | Post 7 | Conversation 42 |
| Go Back inside Chats | Chats | Post 7 | Empty |

**Switching pages preserves a place. Going Back removes a destination.** Both can look like a horizontal slide. If leaving the conversation should always close it, one shared stack may be enough. Ask this question before choosing the animation.

## How much state does that take?

```swift
enum Page { case camera, feed, chats }
enum FeedRoute: Hashable { case post(Int) }
enum ChatRoute: Hashable { case conversation(Int), profile(Int) }

struct Navigation {
  var page = Page.feed
  var feed: [FeedRoute] = []
  var chats: [ChatRoute] = []

  mutating func openConversation(_ id: Int) {
    chats = [.conversation(id)]
    page = .chats
  }
}
```

One window can own this value in `@State`. Bind the [pager's selection](https://developer.apple.com/documentation/swiftui/tabview) to the page and each [navigation stack](https://developer.apple.com/documentation/swiftui/navigationstack) to its path. A tap on Chats sets `navigation.page = .chats`. A notification calls `navigation.openConversation(42)`. The latter deliberately replaces the Chats path, so repeated notifications don't push duplicates and Back goes to the inbox. A different product could choose to keep the previous conversation underneath.

The binding works in both directions. The model can open a conversation, and SwiftUI can shorten the bound path when the user goes Back. Both write the same history. If leaving requires a decision, make that part of the interaction before discarding the user's work.

Use [lightweight route values](https://developer.apple.com/documentation/swiftui/understanding-the-navigation-stack) to identify the content. Load the conversation from its owner. A path full of stored views or copies of messages is hard to restore and easy to let go stale.

## Who chooses where a conversation opens?

Suppose a window and a nested panel each have their own observable navigator. The inbox should use the navigator wherever it appears. Its row just needs a conversation and an action.

```swift
struct Inbox: View {
  @Environment(Navigator.self) private var navigation
  let conversation: Conversation

  var body: some View {
    ConversationRow(conversation: conversation, open: navigation.openConversation)
  }
}
```

For an explicit “Open in main window” action inside the panel, the caller can instead pass `open: window.openConversation`. The same row supports both behaviours.

In a mounted Mac SwiftUI test, each inbox opened conversations in its own history. The explicit action reached the main window from inside the panel. Replacing the window's navigator updated both current window actions. A saved copy of the old method still targeted the original navigator. Recheck the session before applying delayed results.

An initializer makes a missing required argument a compile error. A [typed environment lookup](https://developer.apple.com/documentation/swiftui/view/environment%28_%3A%29) selects one instance of a type at a given location. Omitting the provider can compile and [fail when SwiftUI reads the object](https://developer.apple.com/documentation/swiftui/environment). Use an optional lookup when the view has meaningful behaviour without it.

See [Arguments and the environment](../APPLE.md#choose-between-arguments-and-the-environment) for the starting guideline.

## When does a separate model earn its place?

| Situation | First design to try |
| --- | --- |
| The view displays synchronous observable state | Read the existing owner directly. |
| A label and a Stop button use the same background status | One parent task reads the sequence. Pass the value and an action to the children. |
| A screen coordinates drafts, validation, a pending save and retry | Give that work a feature model. One screen can justify it. |
| A link, notification and several screens can open the same destination | Put the decision in a window-owned navigation model. Give callers the operation they need. |
| Several windows share sign-in but navigate independently | Share the account session. Create the navigation state inside each [window's hierarchy](https://developer.apple.com/documentation/swiftui/windowgroup). |
| A drag is halfway across the screen | Keep progress, velocity and cancellation in the container. Commit the selected page once the transition succeeds. |

A value works well when the parent is the natural place to make changes. An `@MainActor @Observable` reference is useful when multiple callers need one identity or when independent views should track different properties. A feature can also accept just `openConversation` as an argument.

### A notification arrives while someone is editing

Suppose the user is writing a reply in conversation 17 when a notification for 42 arrives. The editor knows whether the draft is saved. The window knows which conversation the notification requested. Which of those decisions belongs in the view?

- If the draft autosaves and the user tapped the notification, the window can open 42 immediately. Returning to 17 loads its draft.
- If leaving could discard an edit, the window can remember the requested destination while the editor offers Save, Discard or Cancel. On Cancel, clear the request and keep 17 open. If saving fails, keep the draft and show the error. Only navigate after a successful save or an explicit discard.

One screen can justify a presentation model here. The editor can handle validation, saving and retry with ordinary methods. It never needs the list of pages in the app. The window coordinates the departure without learning how to save a message. The view can still own focus and the text selection.

### What the SwiftUI experiments showed

In a mounted Mac SwiftUI fixture, four updates to eight labels produced 32 stream deliveries with a task in each label. One task at the parent produced four deliveries, whether the parent passed a value down or updated a shared observable object. The subscription owner made the difference.

In a second fixture, twelve changes to the chat path caused the feed label's body to run twelve times when both labels read a single observable `routes` property. When each read its own property on the same object, the feed label's body ran zero times during those changes. Two objects gave the same result. Passing just the relevant value also kept the feed label quiet. This reflects [SwiftUI's property tracking](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app). The counts measure deliveries and body evaluations. Frame timing requires a separate measurement.

## What happens at sign-out?

Replacing the account input alone left an old path and an unsent draft in a mounted SwiftUI view. Supplying a new navigation object cleared the path but left the old local draft. The two values had different owners.

Give a new authenticated session fresh navigation. If the entire signed-in interface must start clean, give the subtree that owns its local state a [new identity](https://developer.apple.com/documentation/swiftui/view/id%28_%3A%29). Logging out and back into the same account can still represent two sessions. Avoid resetting the whole subtree for an ordinary page change if the draft should survive it.

For a link that arrives during sign-in, decide whether to defer it. Here the last supported link wins. Consume it once after checking the new account can open the destination. If resolving a link suspends, check cancellation, the current login, newer requests and any intervening navigation before applying the result. The user may have gone somewhere else and back.

For restoration, save the committed page and lightweight paths with a schema version and account association. Validate them on launch. A fresh valid link should take precedence over old history. [Scene storage](https://developer.apple.com/documentation/swiftui/scenestorage) is useful for small per-scene hints. Its persistence schedule is controlled by the system. Keep credentials and irreplaceable drafts with an appropriate durable owner.

## When should UIKit own the gesture?

Try the arrangement that matches the intended behaviour first.

- **Swipe between sections even from a detail.** Put a stack in each page. Check whether switching sections preserves the open detail.
- **Swipe between roots only.** Put the pager inside a stack. A pushed detail then covers the pager. If you keep separate histories, bind the stack to the active section's path.
- **Control exactly when a gesture can start or finish.** Consider a [UIKit recognizer in SwiftUI](https://developer.apple.com/documentation/swiftui/uigesturerecognizerrepresentable) or a [custom UIKit container](https://developer.apple.com/documentation/uikit/creating-a-custom-container-view-controller) hosting SwiftUI content. Let it own the interaction and report the committed result to the same model.

Test both an edge swipe and one beginning inside the content. On iOS 26 and later, a UIKit navigation controller can also recognize [Back across its content area](https://developer.apple.com/documentation/uikit/uinavigationcontroller/interactivecontentpopgesturerecognizer). A [page animation can finish without a page change](https://developer.apple.com/documentation/uikit/uipageviewcontrollerdelegate/pageviewcontroller%28_%3Adidfinishanimating%3Apreviousviewcontrollers%3Atransitioncompleted%3A%29). Avoid making an offscreen page's construction or a partial swipe start a camera or mark a message as read.

### What changed when we moved the stack?

We tried the same open post and conversation on iPhone 16 Pro simulators running iOS 18.6 and 27.0. In both, a right swipe starting about 72 points inside the conversation returned to the post when each page had its own stack. With a stack around the pager, the conversation stayed open. A UIKit pager configured to scroll only at the root also kept it open. Starting about two points from the leading edge returned to the inbox in all three layouts. The result can change with the content, gesture or OS version.

One check caught something the route tests missed. We relaunched in Chats with a post open in Feed. On iOS 18.6 the offscreen page's path still contained the post, yet selecting Feed showed its root. Creating the stack on first selection fixed this particular test. Swapping layouts then exposed the same mismatch in Chats. A SwiftUI outer stack and a UIKit pager hosting SwiftUI stacks both restored the post correctly. The original stack per page worked on 27.0. Keep workarounds inside the container and retest them when the supported versions change.

**Review check.** Open a detail in each section. Cancel a drag. Complete one. Go Back. Open the same link twice. Relaunch. Change accounts during a pending lookup. Check both the visible screen and what one more Back action will do.

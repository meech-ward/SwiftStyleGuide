# Writing Swift

[Guide home](../README.md) · [Base Swift guide](../STYLE_GUIDE.md) · [Apple additions](../APPLE.md)

Two chapters go deeper into everyday Swift decisions.

- [Values, functions and collections](ValuesAndFunctions.md) covers type inference, transformations, loops, where a function belongs, and when a new type makes the caller's job easier.
- [Protocols and dependencies](ProtocolsAndDependencies.md) covers concrete types, shared capabilities, protocol extensions, and how to give a feature the resources it needs.

## Find a rule

### Designing an API

- [What should the call site look like?](../STYLE_GUIDE.md#2-write-the-call-site-first)
- [Should this be a method, a free function, or a static function?](ValuesAndFunctions.md#use-swifts-natural-home-for-a-function)
- [When should I spell out a local type?](ValuesAndFunctions.md#infer-locals-when-the-expression-tells-the-story)
- [Which decisions belong in a protocol extension?](ProtocolsAndDependencies.md#decide-what-belongs-in-an-extension)
- [When should I extract a module?](../STYLE_GUIDE.md#8-put-policy-where-it-belongs)
- [Would I design this library the same way today?](../STYLE_GUIDE.md#reconsider-the-whole-library-design)

### Handling failure and asynchronous work

- [Should the caller see a specific error type?](../STYLE_GUIDE.md#choose-the-error-the-caller-needs) · [How do I keep the success path flat?](../STYLE_GUIDE.md#guard-success-and-handle-failure-in-place)
- [Is this state, an event, or an operation?](../STYLE_GUIDE.md#5-separate-state-events-and-operations)
- [What does a slow subscriber receive?](../STYLE_GUIDE.md#events)
- [Do I need a job object to report progress?](../STYLE_GUIDE.md#operations)
- [Should I await inside a loop?](ValuesAndFunctions.md#loops-and-asynchronous-work)
- [How do I keep an old reply from replacing a newer search?](../Examples/LatestSearch.swift) · [Which decisions must stay together?](../STYLE_GUIDE.md#protect-the-whole-operation)
- [Where should this work run?](../STYLE_GUIDE.md#spend-concurrency-where-it-helps) · [Who stops it?](../STYLE_GUIDE.md#7-give-work-an-owner-and-an-end)

### Building an app

- [Who creates shared resources?](ProtocolsAndDependencies.md#assemble-features-where-their-dependencies-live)
- [What should the first frame show?](../APPLE.md#what-should-the-first-frame-show)
- [Where does SwiftUI state belong?](../APPLE.md#3-choose-swiftui-storage-by-ownership) · [Arguments or environment?](../APPLE.md#choose-between-arguments-and-the-environment)
- [Who owns navigation?](../APPLE.md#treat-navigation-as-application-logic) · [What should happen when a view disappears?](../APPLE.md#4-match-work-to-the-lifetime-that-needs-it)
- [Which targets should default to the main actor?](../APPLE.md#choose-the-default-isolation-for-each-target)
- [How should I adapt framework callbacks?](../APPLE.md#5-adapt-apple-frameworks-at-the-boundary)

### Reviewing and shipping

- [Which tests earn their place?](../STYLE_GUIDE.md#9-test-the-promise-a-caller-relies-on) · [What should I check on screen?](../APPLE.md#6-review-the-actual-experience)
- [What makes code easy to scan?](../STYLE_GUIDE.md#10-make-code-easy-to-scan)
- [Which Swift toolchain should I support?](../STYLE_GUIDE.md#1-choose-the-toolchain-deliberately) · [Which Apple runtimes?](../APPLE.md#1-check-the-oldest-runtime-you-support)
- [What belongs in a patch release?](../STYLE_GUIDE.md#maintain-the-current-release)
- [What should I ask in code review?](../STYLE_GUIDE.md#review-a-change)

## How to read a recommendation

**House style** means a preference. For example, I [infer most local types](ValuesAndFunctions.md#infer-locals-when-the-expression-tells-the-story). A project can reasonably choose differently.

Other recommendations reflect [Swift conventions](ValuesAndFunctions.md#use-swifts-natural-home-for-a-function), [measured costs](ValuesAndFunctions.md#pick-the-algorithm-before-the-syntax), or [language behaviour](ProtocolsAndDependencies.md#a-difference-you-can-test). The distinction matters when deciding whether to make an exception. [Research](../Research/README.md) goes into the tradeoffs and the experiments behind them.

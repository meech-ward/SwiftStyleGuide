# Research

[Swift guide](../STYLE_GUIDE.md) · [Apple platforms](../APPLE.md) · [Runnable examples](../Examples/README.md)

I want the guide to be short enough to use while I’m writing code. Sometimes the reason for one sentence takes a whole experiment to explain. Those experiments live here.

A sensor reports 72 and then 73. The recorder sees 73 twice. Did the sensor send the wrong numbers?

In [this experiment](../Examples/OrderedCallbacks.swift), both callbacks handed the recorder the same mutable object. By the time it looked, the value had changed. Saving the number during each callback fixes that particular problem. [What else has to go right to preserve the order?](CallbacksAndQueues.md#keep-readings-in-order)

## Pick a question

- [Is this still the edit I approved?](ReviewedEdits.md) Which version to send, where to check it and what a lost reply leaves open.
- [How can two correct reads produce the wrong answer?](ReadingState.md) What a snapshot gives you and how a reader can accidentally keep its owner alive.
- [Do I need a serial queue or a custom executor?](CallbacksAndQueues.md) How to preserve callback order, capture changing values, and avoid starting work on a closed connection.
- [Who owns navigation and screen state?](NavigationAndPresentation.md) What Back should do after a deep link, a cancelled swipe, or a change of account.
- [How do I get the same formatting in Xcode, VS Code, and the terminal?](Formatting.md) A shared configuration and a way to compare the actual output.
- [Which failures should stop a merge?](ContinuousIntegration.md) How a build can catch something a type check misses, and how a test command can succeed without running any tests.
- [Can an older compiler still get a fix?](ToolchainSupport.md) How SwiftPM chooses between releases when another dependency changes what the app can use.

## How much should I trust a result?

A Swift language guarantee, a result on one toolchain, and my preference carry different weight. Look for the source, the conditions of the experiment, and the tradeoff behind the recommendation. When those conditions change, [try it again](../REVIEW.md#update-review). If you find a counterexample, [show me the code](../CONTRIBUTING.md).

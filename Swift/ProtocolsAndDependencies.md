# Protocols and dependencies

[Guide home](../README.md) · [Base guide](../STYLE_GUIDE.md) · [Values, functions and collections](ValuesAndFunctions.md)

**House style** · Start with concrete code. Pass a value when the caller knows the answer, a function when it chooses one operation, or a concrete object when several operations share state or a lifetime. Introduce a protocol for a meaningful shared capability. Skip any step that would obscure the problem.

## Put the decision at the right level

Consider the [cache cleaner](ValuesAndFunctions.md#start-with-a-value-and-a-question). The right input changes as the job changes.

| What the caller needs | What to give the code | Reason |
| --- | --- | --- |
| A repeatable decision for all pages in one sweep | `at: Date` | Sampling once gives the whole batch one cutoff. |
| A fresh time on every attempt | A function such as `now: () -> Date` | The algorithm controls when to sample. A test can supply successive instants. |
| Delays and deadlines | A suitable `Clock` | The same time model governs elapsed time and suspension. |
| Removal through a caller-selected store | `remove: (String) async throws -> Void` | One operation is sufficient, and a method can be passed as a value. |
| A cache with configuration and a lifetime | A concrete store | One owner coordinates resources and cleanup. |
| A family of interchangeable stores that must agree on read, write and removal semantics | Consider a small protocol | Each implementation can be tested against the same contract. |

### If I only need one function, give me the function

I could give the [cleanup loop](ValuesAndFunctions.md#await-work-on-an-existing-collection) the whole store.

```swift
try await removeExpiredPages(pages, at: now, from: store)
```

I’d pass the removal method directly.

```swift
try await removeExpiredPages(pages, at: now, remove: store.remove)
```

The call is a little longer. The payoff is in the test. Given two pages, `/old` and `/fresh`, I can see what would have been deleted without setting up a store.

```swift
var removed = [String]()
try await removeExpiredPages(pages, at: now) { removed.append($0) }
#expect(removed == ["/old"])
```

With this guide’s [package settings](../STYLE_GUIDE.md#spend-concurrency-where-it-helps), the cleanup loop can stay on the caller’s actor and await one removal at a time. Start with an ordinary function parameter here. Adding `@Sendable` would reject the test’s capture of `removed`. Require it when the operation must be safe to share across isolation domains.

For a helper that simply awaits its argument, test a plain function and a closure using actor-owned state. In Swift 6.4, `await Result { try await lookup(key) }` accepts both. When that behaviour is part of a public API, [check the isolation of both the helper and its closure](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0461-async-function-isolation.md). An awaited function still follows its own isolation.

A closure that captures a store can keep that store alive. Decide whether the closure escapes, whether callers may invoke it concurrently and what it captures. Several closures that must all reference the same transaction are a reason to pass the transaction itself.

### Assemble features where their dependencies live

**House style** · Pass each feature the dependencies it uses through ordinary parameters. Assemble related features together where their shared resources are created. This might be application startup, sign-in, a command invocation or the start of a server request.

For example, an account session creates its database and API client once. It builds `Invoices(database: database, api: api)` and `Exports(database: database, files: files)`. Both features share the database. Only the invoice feature receives the API client. A screen that needs invoices can receive the assembled `Invoices` value.

Group resources that genuinely share a lifetime. If switching accounts must replace both the client and database, a session is a natural place to coordinate that change. Keep unrelated services out of the session. Passing an entire application container to every feature hides what each one can reach.

Suppose an app, server and test use the same cleanup workflow. Construct the real store where its lifetime starts. At the point that assembles the feature, bind the store's removal method to the workflow. The screen or command can receive a single `cleanCache()` operation. It has no reason to know about the file system, a clock or a database. Tests of expiry can still use plain dates.

**Review check** · Suppose exports start writing an audit log. Ideally the change affects the export feature and the code that builds it. If several unrelated initializers now have to forward a logger, try constructing the feature closer to its owner and passing the finished feature or one operation. A long initializer is a reason to review responsibilities. Shortening it alone is a poor reason to introduce a container.

## Decide what belongs in an extension

`extension CachedPage` adds a member to one type. It requires no protocol. A constrained extension such as `extension Sequence where Element == CachedPage` makes a member visible on every matching sequence in scope. Use that reach when the operation makes sense across those sequences, including single-pass inputs.

Before introducing a protocol, describe the behaviour every conformer promises and identify the caller that relies on it. A test that can pass a value or a function rarely needs a protocol mirroring every method of a service. Declare customization points as requirements so they work through the protocol.

**House style** · Share behaviour when the protocol gives you enough information to implement it well. Consider what the caller can assume about results, side effects and cost.

| Situation | Where the implementation belongs | Example |
| --- | --- | --- |
| One algorithm follows from existing requirements and callers need no customization | A helper in a protocol extension | Build a filename from a stem and the format's suffix. |
| Conformers can specialize the operation and the shared implementation has predictable behaviour and cost across conformers | A protocol requirement with a default in an extension | `Collection.isEmpty` can compare the start and end indices. |
| Correctness, effects or cost depend materially on the implementation | A protocol requirement each conformer implements explicitly | Each store decides how to look up a key without loading its contents. |

### A difference you can test

An exporter needs a filename suffix and a media type. Each format can customize both. Here is the working version.

```swift
protocol ExportFormat {
  var fileExtension: String { get }
  var mediaType: String { get }
}

extension ExportFormat {
  var fileExtension: String { "txt" }
  var mediaType: String { "text/plain" }

  func filename(stem: String) -> String {
    "\(stem).\(fileExtension)"
  }
}

struct CSV: ExportFormat {
  var fileExtension: String { "csv" }
  var mediaType: String { "text/csv" }
}

func uploadMediaType(for format: some ExportFormat) -> String {
  format.mediaType
}
```

**Language behaviour** · Remove just `var mediaType: String { get }` from the protocol, leaving both implementations in place. Both versions compile. The [Swift 6.4 example](../Examples/LanguageChoices.swift) shows the two cases side by side. It reads the same `CSV` value through `FileFormat`, which requires only the suffix, and `ExportFormat`, which also requires the media type.

| Expression | With the requirement | Without the requirement |
| --- | --- | --- |
| `CSV().mediaType` | `text/csv` | `text/csv` |
| `uploadMediaType(for: CSV())` | `text/csv` | `text/plain` |
| `(CSV() as any ExportFormat).mediaType` | `text/csv` | `text/plain` |

Without the requirement, code that only knows `ExportFormat` selects the extension's member. A same-named member on `CSV` can hide that difference in a concrete test. The shared `filename(stem:)` algorithm intentionally lives in the extension and calls a requirement, so it gets the CSV suffix through the protocol.

The text defaults here illustrate dispatch. For a library supporting binary formats, require each format to supply its media type to prevent a silent plain-text fallback. Test through the interface the consumer uses. See [Swift protocol extensions](https://docs.swift.org/swift-book/documentation/the-swift-programming-language/protocols/#Protocol-Extensions).

### When a default hides work

Swift's `Collection` declares [`isEmpty` as a requirement](https://github.com/swiftlang/swift/blob/swift-6.4.0-RELEASE/stdlib/public/core/Collection.swift#L492) and [supplies a default](https://github.com/swiftlang/swift/blob/swift-6.4.0-RELEASE/stdlib/public/core/Collection.swift#L1087-L1089) that compares the start and end indices. A conformer can use that implementation or supply its own.

Consider a store for binary files with `data(for:)` and `contains(_:)` as requirements. The caller writes `try await store.contains(key)` either way. A default of `try await data(for: key) != nil` is convenient for an in-memory store. On disk it could read a 500 MB file to answer a yes-or-no question. A metadata lookup may also succeed when reading the contents would fail.

Require each store to implement `contains(_:)` explicitly. Define it as a check for the presence of a key. An in-memory store can check its keys, and a database can use an existence query.

**Review check** · Call `contains(_:)` through the protocol for a missing key and a present key with an empty payload. Expect `false` and `true` respectively. For a disk store, verify that neither check reads the payload.

## Choose how the caller sees a type

| Form | Useful when |
| --- | --- |
| `CSV` | The implementation is known and exposing it is fine. |
| `some ExportFormat` as a parameter | Each call can supply a conforming type. The function only needs its capabilities. |
| `<F: ExportFormat>` | The signature must name a type to relate multiple inputs, an associated type or a result. Two separate `some` parameters can represent different types. |
| `some ExportFormat` as a result | The implementation chooses one underlying type for a given set of generic arguments and hides its name while preserving its identity. |
| `any ExportFormat` | A variable may hold different conforming types over time, or a collection needs mixed formats. The static type hides the concrete identity. |

If the algorithm needs a relationship between types, preserve it in the signature. A constraint on an associated type, such as `some Sequence<CachedPage>`, can express exactly what a single-pass algorithm needs. Choose the abstraction for the behaviour exposed to the caller. Measure before claiming a performance difference.

Further reading includes [opaque and boxed protocol types](https://docs.swift.org/swift-book/documentation/the-swift-programming-language/opaquetypes/) and [Embrace Swift generics](https://developer.apple.com/videos/play/wwdc2022/110352/).

# Values, functions and collections

[Guide home](../README.md) · [Base guide](../STYLE_GUIDE.md) · [Protocols and dependencies](ProtocolsAndDependencies.md)

**House style** · Prefer pure transformations, inferred local types and functions that do one useful thing. Keep effects visible. Put a function where a Swift caller would look for it.

## Start with a value and a question

A cache cleaner has to remove expired pages. It needs a list of candidates, a definition of expiry and one instant against which to evaluate them.

```swift
import Foundation

struct CachedPage {
  let path: String
  let expiresAt: Date
}

extension CachedPage {
  func isExpired(at instant: Date) -> Bool {
    instant >= expiresAt
  }
}

func expiredPaths(in pages: [CachedPage], at instant: Date) -> [String] {
  pages
    .filter { $0.isExpired(at: instant) }
    .map(\.path)
}
```

The caller can pass `Date.now` once. Every page gets the same cutoff, including pages that expire while a large batch is being processed. A test can pass the exact expiry instant. The function returns the paths in input order. Deleting those paths is a separate effect.

There are three independent choices here. The predicate is pure. It lives on a type because one page clearly owns the question. The batch operation is a function with explicit inputs. Neither operation requires an object that knows about storage or a clock.

## Infer locals when the expression tells the story

**Default** · Let the compiler infer local types from a constructor, an existing value or a transformation with a clear result. Give the binding a name that explains its role. Prefer `let` until mutation has a job.

| Use | Why |
| --- | --- |
| `let paths = expiredPaths(in: pages, at: cutoff)` | The result is understandable at the call site. |
| `let pages = [CachedPage]()` | The constructor supplies the element type. |
| `let pages: [CachedPage] = []` | Equally valid. The empty literal needs context, and the annotation supplies it. |
| `let flags: UInt8 = 0b1000_0000` | The byte width is part of the data format. |
| `let format: any ExportFormat = CSV()` | This deliberately chooses an [interface](ProtocolsAndDependencies.md#a-difference-you-can-test). Keep the concrete type when that choice has no purpose. |

**Language behaviour** · Swift uses type context when it selects operations. With no other context, `let half = 1 / 2` performs integer division and yields zero. `let half: Double = 1 / 2` yields 0.5. Converting the integer result afterward is too late. For integer variables, convert both operands before floating-point division and decide what zero in the denominator means.

Spell out the type when it carries meaning, disambiguates an overload, constrains an exported property, or helps a reader understand an unfamiliar boundary. Preserve public signatures deliberately. See [The Swift Programming Language on type annotations](https://docs.swift.org/swift-book/documentation/the-swift-programming-language/thebasics/#Type-Annotations).

## Pick the algorithm before the syntax

Prefer the operation that asks the exact question. These examples assume an array and a pure predicate.

| Question | Expression | Consequence |
| --- | --- | --- |
| Does anything qualify? | `pages.contains { $0.isExpired(at: cutoff) }` | Can stop on the first match |
| Which page qualifies first? | `pages.first { $0.isExpired(at: cutoff) }` | Can stop on the first match and returns the page |
| How many qualify? | `pages.count { $0.isExpired(at: cutoff) }` | Counts without building an array of matches |
| Which paths qualify? | `expiredPaths(in: pages, at: cutoff)` | Returns a new array in the original order |
| Need to stop at the tenth match? | A loop with an explicit `break` | The predicate runs once per visited element |

```swift
func firstTenExpiredPaths(in pages: [CachedPage], at cutoff: Date) -> [String] {
  var paths: [String] = []
  for page in pages where page.isExpired(at: cutoff) {
    paths.append(page.path)
    if paths.count == 10 { break }
  }
  return paths
}
```

**Measured cost** · In the [Swift 6.4 search example](../Examples/LanguageChoices.swift), the first match was third in an array of 10,000 elements. Both `contains(where:)` and [`first(where:)`](https://developer.apple.com/documentation/swift/sequence/first%28where%3A%29) took three predicate calls. An eager `filter` followed by `.first` took 10,000. All three have linear worst-case cost.

A lazy pipeline can limit the **result** without limiting how often a predicate runs. In the [first ten comparison](../Examples/FirstTen.swift), only the first ten of 10,000 pages matched. Building the array with `lazy.filter`, `prefix(10)` and `map` made 20,001 predicate calls. When the eleventh page also matched, that dropped to 22. The loop made ten calls in both cases. Use the loop when stopping at that match matters.

These counts depend on the input and the standard library implementation. The examples count predicate calls. Measuring elapsed time would require a separate experiment.

Use `map` for one output per input. Use `compactMap` only when discarding absent results is the intended contract. A parser that silently loses invalid records is usually a bad importer. Return or throw enough information to locate a bad record.

A lazy pipeline defers work. Keep its transformations pure unless the timing and number of calls are part of the contract. For building a dictionary or another copy-on-write collection, [`reduce(into:_:)`](https://developer.apple.com/documentation/swift/sequence/reduce%28into%3A_%3A%29) can avoid repeatedly constructing new accumulators. A direct loop can be clearer.

## Loops and asynchronous work

**House style** · Prefer transformations for pure data processing. Reach for a loop just as readily when each step awaits work. A loop can express exactly when the next operation may start, even if the body is a single line.

### Await work on an existing collection

The pages are already available. Each removal must finish before the next one starts. Use a regular `for` loop and put `await` on the operation.

```swift
import Foundation

func removeExpiredPages(
  _ pages: [CachedPage],
  at cutoff: Date,
  remove: (String) async throws -> Void
) async throws {
  for page in pages {
    try Task.checkCancellation()
    guard page.isExpired(at: cutoff) else { continue }
    try await remove(page.path)
  }
}
```

An error stops the sweep. Earlier removals remain in effect. If the caller requires rollback, the storage layer needs a transactional operation. A store method or a small test closure can supply `remove`.

### Await the next element

Now suppose a server tells the cache which paths have changed. The next path can arrive at any time. Use [`for await`](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0298-asyncsequence.md#detailed-design) to consume the sequence.

```swift
func processInvalidations(
  _ paths: some AsyncSequence<String, Never>,
  remove: (String) async throws -> Void
) async throws {
  for await path in paths {
    try Task.checkCancellation()
    try await remove(path)
  }
  try Task.checkCancellation()
}
```

The two `await`s have separate jobs. The loop awaits the next path. The body awaits removal before the loop asks for another path. Here the sequence itself cannot throw. Use `for try await` when reading the next element can fail, even if the body is synchronous.

Some sequences end normally on task cancellation. The final check makes cancellation visible to the caller in that case. A check after the loop cannot interrupt a suspended read. The source must support cancellation for prompt shutdown.

### Choose overlap deliberately

The loop controls when this consumer asks for another element. An independent producer can still get ahead. For example, an [`AsyncStream`](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0314-async-stream.md#buffering-values) can buffer or drop updates while removal is suspended. Define the [delivery contract](../STYLE_GUIDE.md#events) separately.

Avoid starting an unstructured `Task` per element just to fit asynchronous work into `forEach`. The caller can return before those tasks finish, and failures no longer propagate through the loop. When independent operations should overlap, use [structured concurrency](../STYLE_GUIDE.md#6-choose-isolation-and-concurrency-separately) and limit how many can be in flight. Decide whether outputs must retain input order.

## Use Swift's natural home for a function

The [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/#prefer-method-and-properties-to-functions) favour a method or property when there is an obvious `self`. A method can be a pure function. An extension on an existing type is one way to organize it.

| Design pressure | Starting point | Example |
| --- | --- | --- |
| A fact intrinsic to one value, cheap to read | Computed property | `invoice.outstandingBalance` |
| A question about a value with another input | Instance method | `page.isExpired(at: cutoff)` |
| A result constructed for a particular type | Initializer or static factory on the result type | `Color.rgb(…)` on a domain color type |
| Symmetric inputs with no natural receiver | Free function | `min(a, b)` |
| Established mathematical notation | Free function | `sin(angle)` |
| A group of functions already has an independent module | Use the module name for qualification | `CSV.encode(rows)` |
| Related stateless operations share a meaningful name inside one module | Prefer static members on a caseless enum | `InvoiceExport.rows(for: invoices)` |
| Reusable configuration, identity, lifetime or a meaningful invariant | A type that owns that responsibility | `CSVEncoder(delimiter: ";")` |

When extending a type you own, put behaviour where it makes sense to the caller. For standard or third-party types, keep app-specific policy local. A public `String.isValid` has no clear meaning across clients. A validated `ProductCode` can express which strings are acceptable and prevent invalid values from spreading.

### Group related stateless functions

**House style** · When several functions belong to a single concept, have no natural receiver and share no stored configuration, prefer static members on a caseless enum. Two screens can call `InvoiceExport.rows(for: invoices)` and `InvoiceExport.filename(for: period)`. Completion on `InvoiceExport.` shows the related operations together.

In a [main-actor-by-default target](../APPLE.md#choose-the-default-isolation-for-each-target), even a pure synchronous function can inherit main actor isolation. For an export used by workers, try `nonisolated enum InvoiceExport` and check the isolation of its inputs and results too. Verify that the worker can call `rows(for:)` without an actor hop.

Keep a lone helper local. Avoid catch-all names such as `Utils`. Give shared configuration or resources an explicit owner. Keep mutable static state out of the namespace.

**Review check** · Can you move the functions together without pulling in either screen? Pass the inputs they need. If the code later [earns its own module](../STYLE_GUIDE.md#separate-known-responsibilities-early), a module named `InvoiceExport` can expose top-level functions with the same call sites. Callers need the import and the new module needs access to the input types. A namespace alone cannot enforce that independence.

## Let a type carry meaning

Use a struct for a value callers should be able to copy and change independently, an enum for mutually exclusive alternatives, a class for shared reference identity, and an actor for shared state whose mutations need isolation. A struct can still contain shared references. Verify the value semantics you promise.

Prefer small functions over objects created only to call a single method. Introduce a type when it can make invalid states difficult to construct, distinguish otherwise interchangeable inputs, or keep real configuration together. For example, an account ID and a project ID may both arrive as strings. Distinct types let the compiler reject a swapped pair.

**Review test** · If the function receives all the data it needs and returns a useful result, start there. If every caller must remember the same validation or keep several parameters consistent across calls, consider giving that responsibility to a type.

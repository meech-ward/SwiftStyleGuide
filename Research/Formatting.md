# How do Xcode, other editors and the CLI agree?

[Guide home](../README.md) · [Code style](../STYLE_GUIDE.md#10-make-code-easy-to-scan)

Use the Swift toolchain's formatter everywhere. Check one `.swift-format` into the project root above the source files. Select the same toolchain in each editor. Compare whole files, since formatting a selection can leave the rest of the file unchanged.

## Set up a project

Download [the configuration](../.swift-format) or copy it from the guide folder your agent used. Save it as `.swift-format` at the root of your project. Compare it with any existing configuration before adopting changes.

If you keep the guide under `docs/swift`, this command leaves any existing file in place.

```sh
cp -n docs/swift/.swift-format .swift-format
```

That is the only file needed for formatting. Optionally merge the [Swift section for EditorConfig](../Examples/Formatting/editorconfig.sample) into `.editorconfig` for indentation while typing and line endings. [Xcode supports these settings](https://developer.apple.com/documentation/xcode-release-notes/xcode-16-release-notes). Keep wrapping rules in `.swift-format`.

| Where | How to format |
| --- | --- |
| Xcode | Editor → Structure → Format File with ‘swift-format’. Re-Indent is a separate command. |
| VS Code | Use the [Swift extension](https://marketplace.visualstudio.com/items?itemName=swiftlang.swift-vscode), [select the toolchain](https://github.com/swiftlang/vscode-swift/blob/main/userdocs/userdocs.docc/Articles/Topics/supported-toolchains.md) and choose Format Document. If multiple providers appear, select Swift as the default for Swift files. |
| Other SourceKit-LSP editors | Choose the language server for whole-document formatting. [SourceKit-LSP uses the closest configuration](https://github.com/swiftlang/sourcekit-lsp/blob/main/Sources/SwiftLanguageService/DocumentFormatting.swift) in preference to editor indentation options. |
| An editor that pipes a buffer to a command | Use `swift format format --assume-filename "$absoluteFilePath" -`. Pass the actual document path so the formatter can find the right settings. |
| Terminal | Preview with `swift format format File.swift`. Write the result with `swift format format --in-place File.swift`. |

Format on save is optional. Pick one provider. Keep file rewrites out of build phases so they never compete with unsaved edits. [Apple discusses this issue in its Xcode Q&A](https://developer.apple.com/videos/play/wwdc2026/8013/?time=2648).

## Why wrap at 120 and keep the result together?

In a comparison across 78 library, test and app files, wrapping at 120 added 231 lines over the original 200-column settings. It saved 504 lines compared with the same preset at 100. We chose 120 to keep ordinary calls compact while making longer signatures easier to review.

Width alone can leave a generic result split across lines. Here is a library signature at 120 with the original settings otherwise unchanged.

```swift
public func connect(_ peripheral: Peripheral, options: [String: Any]? = nil) async -> StreamOf<
  PeripheralConnectionState
> {
```

With `prioritizeKeepingFunctionOutputTogether` enabled, the parameters wrap first.

```swift
public func connect(
  _ peripheral: Peripheral,
  options: [String: Any]? = nil
) async -> StreamOf<PeripheralConnectionState> {
```

We keep [`respectsExistingLineBreaks`](https://github.com/swiftlang/swift-format/blob/main/Documentation/Configuration.md) enabled. A deliberately split call can stay split even if it fits on a line. Identical input should format identically in each editor. Two people can still choose different layouts for a short call.

## Check a toolchain or editor change

From the guide directory, create a scratch file with the shared configuration. The input deliberately exercises indentation, parameter wrapping, the return type and the placement of `else`.

```sh
scratch=$(mktemp -d)
mkdir "$scratch/Sources"
cp .swift-format "$scratch/.swift-format"
cp Examples/Formatting/Sample.swift.in "$scratch/Sources/Sample.swift"
swift format format "$scratch/Sources/Sample.swift" > "$scratch/expected.swift"
echo "$scratch/Sources/Sample.swift"
```

Open the printed path, format the whole file in the editor and save. In the same terminal, run the comparison. An empty diff means the outputs agree.

```sh
diff -u "$scratch/expected.swift" "$scratch/Sources/Sample.swift"
```

In the Swift 6.4 trial, Xcode 27.1's editor, both installed command-line toolchains and SourceKit-LSP agreed on this sample. The language server was tested directly. Individual editor extensions can still choose a different provider.

If results differ, check `swift --version` and run `swift format dump-configuration --effective` from the source file's directory. A [nearer config or an explicit override](https://github.com/swiftlang/swift-format#configuring-the-command-line-tool) can change the result. On macOS, `xcrun --find swift-format` identifies the selected executable.

Review a formatter change in its own diff. Some defaults also edit Swift declarations. For example, the tested formatter moved `public` from an extension to its member. A file that formats identically twice can still receive lint warnings. Decide which diagnostics block a merge separately.

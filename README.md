# Sam’s Swift Style Guide

Write modern Swift with APIs that make sense in autocomplete and tests that double as documentation.

Start with the [**Swift guide**](STYLE_GUIDE.md) for apps, libraries, servers and command-line tools. Add the [**Apple guide**](APPLE.md) for SwiftUI, navigation and Apple frameworks.

[Browse by question](Swift/README.md) · [Run the examples](Examples/README.md) · [Use it with your agent](#use-it-with-your-agent) · [Get the formatter settings](.swift-format)

## Take what you like

- [Swift](Swift/README.md) is organized around questions I ask in code review. Start with one you’re dealing with today.
- [Research](Research/README.md) is where I try to break my own advice. What did I measure? When would I choose differently?
- [Examples](Examples/README.md) are yours to run and change. Try [the test where Ana taps Leave on an old screen](Examples/PrintStudio/Tests/PrintStudioTests/PressDeskTests.swift). Should she lose her new spot in line?
- For formatting, copy [`.swift-format`](.swift-format) into your project root and [set up your editor](Research/Formatting.md#set-up-a-project).

## Use it with your agent

Try one review before installing anything. Give your agent a copy of this repo and point it at [AGENTS.md](AGENTS.md).

```text
Read AGENTS.md in Sam’s Swift guide. Review one function in my project.
Show me the call site before and after. Which rule did you use?
What gets easier? What would you leave alone? Don’t edit files.
```

**Want the latest guide?** The optional [sam-swift skill](skills/sam-swift/SKILL.md) checks `main` once per task and keeps a copy for offline use. Pinning the skill still lets the guide change.

**Want everyone on the same version?** Commit a copy of the guide under `docs/swift/`, including the dotfiles and leaving out `.git/`. Tell your agent to read `docs/swift/AGENTS.md`. Review updates like any other change. This works offline without installing a skill.

<details>
<summary>Install sam-swift with GitHub CLI or Git</summary>

The [helper](skills/sam-swift/scripts/guide.sh) needs Git, a POSIX shell, a writable cache and access to this repository for its first download. You can ask your agent to do the setup.

```text
Install sam-swift from https://github.com/meech-ward/SwiftStyleGuide
for this project. Use gh skill if available. Otherwise copy
skills/sam-swift into your project skills folder. Preserve existing
instructions and skills. Verify which guide revision you can read.
```

Or run this from your project root with [GitHub CLI](https://cli.github.com/manual/gh_skill_install). Check for `gh skill install --help` first. For Claude Code, change `codex` to `claude-code`.

```sh
gh skill install meech-ward/SwiftStyleGuide sam-swift --agent codex --scope project
```

Without `gh`, clone the guide alongside your project if you haven’t already.

```sh
git clone https://github.com/meech-ward/SwiftStyleGuide.git ../SwiftStyleGuide
```

Choose one [project skills folder](https://code.visualstudio.com/docs/agents/reference/agent-skills-reference). This example uses `.agents/skills` for Codex. For Claude Code, use `.claude/skills`. In VS Code, check the selected agent’s locations before copying. Some agents share a folder. The copy stops if the skill already exists.

```sh
skills=.agents/skills
test -f ../SwiftStyleGuide/skills/sam-swift/SKILL.md &&
  mkdir -p "$skills" &&
  mkdir "$skills/sam-swift" &&
  cp -R ../SwiftStyleGuide/skills/sam-swift/. "$skills/sam-swift/"
```

In a new chat, select `$sam-swift` in [Codex](https://developers.openai.com/codex/skills/) or `/sam-swift` in [Claude Code](https://code.claude.com/docs/en/skills) and ask which guide it read. For [Xcode](https://developer.apple.com/documentation/Xcode/extending-and-customizing-agents), check the selected agent’s skills. If yours doesn’t list it, use the file prompt above.

The helper uses one revision for the task. If an update fails, it warns you and uses the last complete cached copy when available. [Update the skill](https://cli.github.com/manual/gh_skill_update) separately when the helper changes. Set `SAM_SWIFT_GUIDE` to an absolute local guide path to skip the network check. [Testing an unpublished checkout?](CONTRIBUTING.md#verify-the-guide)

</details>

To use the installed skill on every Swift change, add a line to your existing project instructions, such as `AGENTS.md` or `CLAUDE.md`.

> Use sam-swift for Swift changes. Start at the call site. Show ordinary use in a test. This project’s explicit decisions take precedence.

### Make it yours

Pick a feature you’re proud of. Ask your agent, “What would you change in this guide to get code like mine?” Keep exceptions in your project instructions or adapt your own copy.

## Where I use these ideas

These three projects are on their **2.x preview branches**.

- [AsyncObservable and AsyncEvents](https://github.com/meech-ward/AsyncObservable/tree/release/2.x) separate state from events. A temperature display needs the latest reading. A recorder needs to know [if it missed one](https://github.com/meech-ward/AsyncObservable/blob/release/2.x/Tests/AsyncEventsTests/DeliveryTests.swift).
- [AsyncCoreBluetooth](https://github.com/meech-ward/AsyncCoreBluetooth/tree/release/2.x) lets a reader end with the connection or resume after a system reconnect. Readings during the gap can be lost.
- [Nearby](https://github.com/meech-ward/AsyncCoreBluetoothExample/tree/release/2.x) shares one Bluetooth session across SwiftUI windows. Pick a device in one window and all the pickers close.

I built [MightFail](https://github.com/might-fail/swift-might-fail) because I like to handle the error in a `guard` and keep going with the value. The helper gives you `any Error`. [Compare it with native Swift alternatives](Examples/LocalFailure.swift) that preserve the specific error type.

## Why I made this

This is how I design Swift apps and libraries. I start at the call site. Can I find the right function in autocomplete? What happens if I call it twice? Can I open a test and see the answer?

I’ve been building iOS apps since 2008. I want to hand this guide to another developer or a coding agent and get back Swift I’d be happy to have written myself.

## Contributing

Disagree with a rule? [Show me the code that makes you want to break it](CONTRIBUTING.md).

### Verify the guide

Run `bash Scripts/check.sh` from the repo root. The [scripts](Scripts/) check the docs and run the examples locally and in [CI](.github/workflows/check.yml). On macOS 26 or later, use full Xcode. You can select it for one command.

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer bash Scripts/check.sh
```

[Requirements and individual checks](CONTRIBUTING.md#verify-the-guide)

## When Swift changes

When Swift gets a new feature, my first thought is *hell yeah, let’s try it.* Then I [compare both versions](STYLE_GUIDE.md#try-new-features) and decide which one I’d rather maintain.

The examples use Swift 6.4 in Swift 6 language mode. The reference builds use Swift 6.4.4 on Linux and Xcode 27.3 on macOS. [How I review new versions](REVIEW.md) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE)

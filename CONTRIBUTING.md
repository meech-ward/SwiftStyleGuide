# Contributing to the Swift Style Guide

[Guide home](README.md) · [Pull request template](.github/pull_request_template.md) · [Changelog](CHANGELOG.md)

The most useful contribution is a small piece of Swift that makes me reconsider a rule.

If you disagree with a recommendation, show the caller before and after. What gets easier? What does the change cost? If a compiler or runtime behaves differently from what the guide says, include the version, a small reproduction, and what actually happened. An issue with a good example is enough to start the conversation.

## Where a change belongs

- Put advice for any Swift project in [STYLE_GUIDE.md](STYLE_GUIDE.md). Expand everyday language and design choices in [Swift/](Swift/README.md). Put Apple framework and UI decisions in [APPLE.md](APPLE.md).
- Keep the rule short. When a decision needs a longer explanation, add a question to [Research/](Research/README.md) and link it from the rule. Say what you tried and where the conclusion stops applying.
- Put a focused reproduction in [Examples/](Examples/README.md) when a reader needs to see the behaviour. For a test, show one ordinary use first. Add a case when it catches a distinct mistake. [The testing section](STYLE_GUIDE.md#9-test-the-promise-a-caller-relies-on) explains how to choose.
- When a default changes, update the corresponding [agent instructions](AGENTS.md) and describe the effect on projects using the guide in the [changelog](CHANGELOG.md). Keep the distinction between a language guarantee and a preference clear.
- Show the smallest affected call when adding a rule. For a surprising compiler result, link the relevant specification or API contract. Make timing and ordering examples runnable. Distinguish language guarantees, measurements, conventions and personal preferences.
- Keep relative links inside the guide so a copied folder works on its own.

## Verify the guide

For a Markdown change, check local links, heading anchors and the shared import example with Python 3.9 or newer.

```sh
python3 Scripts/check-docs.py
```

For changes to [sam-swift](skills/sam-swift/SKILL.md), run `sh Scripts/check-skill.sh`. It uses a temporary local repository to test concurrent readers, interrupted or incomplete updates, offline use and explicit overrides. See [how to try the skill](#try-the-skill-locally).

For the full check, run this from the guide root with Swift 6.4, Bash, Git and Perl. On macOS use macOS 26 or newer, full Xcode, and Python 3.9 or newer. Linux runs the documentation checks when Python is available.

```sh
bash Scripts/check.sh
```

To select Xcode for this command only, use `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer bash Scripts/check.sh`.

The [script](Scripts/check.sh) checks formatting on copies, runs standalone examples in Debug and optimized builds, verifies an intentional isolation diagnostic, tests PrintStudio, and checks its Release demo output. The Mac run also compiles SwiftUI views and exercises the backup model. Check the rendered UI separately when the change affects it.

With Python 3.9 or newer, the check also compiles the [cache cleanup](Swift/ProtocolsAndDependencies.md#if-i-only-need-one-function-give-me-the-function) and [snapshot](Research/ReadingState.md) snippets as tests in a disposable copy of PrintStudio. It verifies the named examples ran in fresh test results. If you change an example, keep the [test fixture](Scripts/README.swift.in) in sync. On Linux without Python, the standalone Swift examples, PrintStudio tests and Release demo still run.

[GitHub Actions](.github/workflows/check.yml) runs on pushes to main and on pull requests. The Mac job also runs `bash Examples/CheckMightFail.sh`, which fetches MightFail 0.3.0. Use **Run workflow** to include the [CI experiment](Examples/CheckCI.sh) or run it separately on a Mac.

## Try the skill locally

Open a disposable project alongside your checkout. Try the actual installation with [GitHub CLI](https://cli.github.com/manual/gh_skill_install).

```sh
gh skill install ../SwiftStyleGuide sam-swift --from-local --agent codex --scope project
export SAM_SWIFT_GUIDE="$(cd ../SwiftStyleGuide && pwd -P)"
sh .agents/skills/sam-swift/scripts/guide.sh
```

The printed path should be your checkout. A local install can record an absolute source path in the installed metadata. Keep that installation in the disposable project. For a team, [commit a reviewed copy](README.md#use-it-with-your-agent) instead.

The helper checks the remote revision before downloading. Each download gets a private directory under `$XDG_CACHE_HOME/sam-swift` or `~/.cache/sam-swift`. Only a complete download replaces the `current` pointer. Older copies can still have readers. Once all tasks have ended, you can clear this cache to reclaim space. The next online use will fetch a fresh copy. A local override skips the cache.

## Before publishing a skill update

Run `gh skill publish --dry-run` from the guide root. Check both the skill and guide revisions. An unversioned [install](https://cli.github.com/manual/gh_skill_install) tries the latest tagged release first and otherwise uses the default branch. Include the updated skill in the intended release. Check that `main` contains the complete guide.

After publishing, try the [README command](README.md#use-it-with-your-agent) in a clean project with no local override. Check discovery in a fresh session and verify which guide it read. A local installation alone cannot verify the hosted version or editor discovery.

## Propose a change

Use the [pull request questions](.github/pull_request_template.md) to explain what a caller gains, a useful exception, and what you verified. Mention any platforms you couldn’t check. For a change in Swift or the SDKs, start with the [update review](REVIEW.md#update-review).

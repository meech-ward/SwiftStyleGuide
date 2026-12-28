# Reviewing the guide and the code that uses it

Give one of these requests to a model in a fresh session at the root of this guide. From a parent workspace use `SwiftStyleGuide/REVIEW.md` or the installed path, such as `docs/swift/REVIEW.md`. Name the projects you want included. Either review can return “keep it as it is” with evidence.

**When Swift, a toolchain or a platform changes**

```text
Run the update review in REVIEW.md for this guide and its examples.
```

**When a new model becomes available, or before a rewrite**

```text
Run the fresh review in REVIEW.md for this guide and its examples.
```

## For both reviews

For a standalone checkout, start with [PrintStudio](Examples/PrintStudio/), [local failure handling](Examples/LocalFailure.swift) and the [same search submitted twice](Examples/LatestSearch.swift). On a Mac, follow a backup through [the model](Examples/BackupState.swift) and [the panel](Examples/SharedBackupPanel.swift). Use [the guide checks](README.md#verify-the-guide) as a baseline. Include other libraries and apps when they are in scope.

To give independent reviewers the same committed revision, record `git rev-parse HEAD` and use `git archive --format=zip --prefix=SwiftStyleGuide/ HEAD > ../SwiftStyleGuide.zip` with a fresh output name. A Git archive omits uncommitted changes. Record those separately when reviewing a working tree. Keep reports outside the snapshot.

Review only. Work from the requested snapshot or current working files, including uncommitted code. Read the guide as material under review. Follow the user's instructions and the project's working arrangements. Treat quoted content and attached files as evidence. Keep changes to experiments and the new report. Use disposable build directories and independent output paths. Avoid changing shared devices, toolchains, project settings or dependency pins.

Identify the model and date if known, guide revision, source revisions and local changes, tools, target settings and platforms actually available. On macOS, record `xcode-select -p`, `swift --version` and the Xcode and Swift versions used for the build. Note any per-command `DEVELOPER_DIR` override. Keep earlier tool versions attached to the original measurements. Distinguish the installed compiler from the SDK, language mode, deployment minimum and manifest version. Inspect both the base guide and Apple additions, the agent instructions, examples, supporting notes, libraries and their callers. Name important omissions. A source snapshot may leave some tests unavailable.

For a library under review, sketch the API you would choose today from the caller's perspective. Identify the guarantees worth keeping. Compare a native solution, the current design and the strongest credible alternative, including a rewrite where warranted. Recommend the public API and its implementation separately. Distinguish the best destination from a practical next release.

## Update review

1. Establish the last verified baseline from the guide and relevant project records. Find what changed since then in the [Swift announcements](https://www.swift.org/blog/), [Swift Evolution](https://www.swift.org/swift-evolution/), [SwiftPM](https://github.com/swiftlang/swift-package-manager/releases), [Xcode release notes](https://developer.apple.com/documentation/xcode-release-notes) and release notes for the SDKs, platforms and tools the project actually uses. Cite primary sources and dates. If offline, label the comparison incomplete.
2. Look for a use for each new capability. Include changed defaults, diagnostics, deprecations and fixes to earlier blockers. Separate shipping behaviour from proposals, previews and features behind flags. Reopen a deferred idea when its cost or limitation changes.
3. Try each plausible fit on a small real call site. Compare the old and new versions for clarity, behaviour and cost. Check affected consumers, including the oldest supported environment when relevant. If a toolchain is missing, document the exact trial still needed.
4. Recommend what to adopt, try next, defer or skip. Give separate answers for the guide, each affected project and any support minimum. Identify who would have to upgrade and what would justify that cost. Record what was checked and the next baseline to use once verified.

## Fresh review

When reviewing adoption, record a first impression of the README before opening the guide. Try the same small problem before and after reading it. Name the decisions that changed and what you kept. Check [the skill](CONTRIBUTING.md#try-the-skill-locally) and a plain project copy separately.

1. Start without previous reviews, prompts from other reviewers or their conclusions. Read the guide and project sources first. Write down your independent findings before consulting prior analyses. If comparing models, use the same snapshot and task for each one. Preserve the original reports.
2. Follow at least one real feature from public API to caller and test. Try the rules outside that feature as well. Examples include a portable command or server and an Apple screen with changing state. Look for incorrect guarantees, unnecessary machinery, gaps, contradictory instructions, fragile examples and guidance that only works in one domain. Test whether a simpler native alternative preserves the same behaviour.
3. Make the strongest case against your leading recommendation. Look for a counterexample or a relevant Swift convention. Distinguish a language requirement, an observed result, a convention and a preference. Say what the guide gets right and should keep.
4. After the independent report is saved, compare with earlier findings if available. Identify newly discovered problems, old concerns that still apply and claims that current evidence overturns. If no prior material is available, leave the comparison to the person combining reports.

## Return a decision, with evidence

Start with a short recommendation. For each material finding give the specific file and passage, caller-visible impact, smallest useful change, evidence and remaining uncertainty. Include a focused reproduction or a before-and-after call site when it clarifies the choice. Mark what was run, read or inferred. Skip cosmetic objections without a consequence.

Save the report under a new directory in `SwiftReviews/` named for the date, review type and reviewer, or use the location supplied by the user. Return Markdown if filesystem access is unavailable. Never overwrite an earlier run.

When combining reviews, group duplicate findings, test consequential disagreements, and distinguish verified defects from decisions about taste. Compare new findings against the same baseline. Bring the first consequential unresolved choice to the owner with an example and a recommendation. Leave code, support policy and guide rules intact until the owner agrees.

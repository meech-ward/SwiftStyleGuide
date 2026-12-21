# Can an older compiler still get a fix?

[Release policy](../STYLE_GUIDE.md#maintain-the-current-release) · [Updating the guide](../README.md#when-swift-changes)

**Only if the whole app can use the release containing the fix.** A tag preserves a version of your library. Whether a client can build that version depends on its toolchain and its other dependencies.

## A backport that worked for one client

In a local SwiftPM 6.4 experiment, a client requested Kit starting at 1.0.0 and allowing later 1.x releases. Kit 1.0.0 used Swift tools 6.0. For the test, Kit 1.1.0 declared a deliberately newer tools version of 6.5.

| What changed | What the Swift 6.4 client received |
| --- | --- |
| Only 1.0.0 and 1.1.0 were available | 1.0.0. The build passed, without changes from 1.1.0. |
| We tagged 1.0.1 from 1.0.0 with its original minimum | 1.0.1. The build passed. |
| We added a package that required Kit 1.1.0 or later in the same major version | Resolution failed. Neither older tag met both packages' requirements. |

[SwiftPM skips releases that require newer tools](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0152-package-manager-tools-version.md). It can only select a version that also satisfies every applicable requirement. A library's own [Package.resolved](https://github.com/swiftlang/swift-package-manager/blob/main/Sources/PackageManagerDocs/Documentation.docc/ResolvingPackageVersions.md) doesn't lock the versions used by its consumers.

## Before raising the minimum

- Check what the new compiler buys the library. If a newer compiler builds the same implementation, that alone is little reason to change the minimum.
- Build a small downstream project from a clean resolution. Check the actual selected tag and exercise the behaviour you intend to ship. A passing build might be using the previous release.
- Record the new minimum and the last release tested with the older tools. A consumer might also have to upgrade Xcode, its build machines or another package.
- For a serious issue, identify affected versions. Consider a focused backport when the impact is high, upgrades are difficult and the fix can be verified on the old line. Publish a new patch tag and leave prior tags intact.

These are maintenance choices. [Swift Collections](https://github.com/apple/swift-collections#minimum-required-swift-toolchain-version) also allows toolchain changes in feature releases. [SwiftNIO](https://github.com/apple/swift-nio#swift-versions) chooses a wider compiler support window. A separate decision governs [Apple deployment targets](../APPLE.md#1-check-the-oldest-runtime-you-support).

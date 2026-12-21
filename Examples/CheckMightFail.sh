#!/bin/bash
# Compile the optional branch in LocalFailure.swift without adding a guide dependency.
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/Sources/Lookup"
cp LocalFailure.swift "$work/Sources/Lookup/"
cat > "$work/Package.swift" <<'SWIFT'
// swift-tools-version: 6.4
import PackageDescription

let package = Package(
  name: "Lookup",
  platforms: [.macOS(.v26)],
  dependencies: [
    .package(url: "https://github.com/might-fail/swift-might-fail.git", exact: "0.3.0")
  ],
  targets: [
    .executableTarget(
      name: "Lookup",
      dependencies: [.product(name: "MightFail", package: "swift-might-fail")],
      swiftSettings: [.enableUpcomingFeature("ApproachableConcurrency"), .treatAllWarnings(as: .error)]
    )
  ]
)
SWIFT
swift run --package-path "$work" -j 2 Lookup | tee "$work/output"
grep -Fxq 'MightFail guard passed' "$work/output"

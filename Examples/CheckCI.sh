#!/bin/bash
# Build disposable packages. Never change the projects or their CI workflows.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
swift --version
mkdir -p Library/Sources/Reports Library/Tests/ReportsTests Helper/Sources/Helper
cat > Helper/Package.swift <<'SWIFT'
// swift-tools-version: 6.2
import PackageDescription
let package = Package(
  name: "Helper",
  products: [.library(name: "Helper", targets: ["Helper"])],
  targets: [.target(name: "Helper")]
)
SWIFT
cat > Helper/Sources/Helper/Helper.swift <<'SWIFT'
#warning("Helper warning")
public let title = "Reports"
SWIFT
cd Library
cat > Package.swift <<'SWIFT'
// swift-tools-version: 6.2
import PackageDescription

let checks: [SwiftSetting] = Context.environment["REPORTS_STRICT"] == "1"
  ? [.treatAllWarnings(as: .error)] : []

let package = Package(
  name: "Reports",
  products: [.library(name: "Reports", targets: ["Reports"])],
  dependencies: [.package(path: "../Helper")],
  targets: [
    .target(name: "Reports", dependencies: ["Helper"], swiftSettings: checks),
    .testTarget(name: "ReportsTests", dependencies: ["Reports"], swiftSettings: checks),
  ]
)
SWIFT
cat > Sources/Reports/Title.swift <<'SWIFT'
import Helper
public func heading() -> String { Helper.title }
SWIFT
cat > Tests/ReportsTests/TitleTests.swift <<'SWIFT'
import Reports
import Testing
@Test func reportTitle() {
  #expect(heading() == "Reports")
}
SWIFT

# Require the intended diagnostic, so unrelated build failures never count as successes.
check() {
  local label="$1" status="$2" pattern="$3" result=0
  shift 3
  "$@" > "$work/log" 2>&1 || result=$?
  if [[ "$status" == pass && "$result" != 0 ]] || [[ "$status" == fail && "$result" == 0 ]] || ! grep -Eq "$pattern" "$work/log"; then
    tail -20 "$work/log" | cut -c1-220 >&2
    exit 1
  fi
  printf '%s (exit %s)\n' "$label" "$result"
  grep -Em1 "$pattern" "$work/log"
}

check "Global flags also reject a path dependency" fail 'error: .*Helper warning' swift test -Xswiftc -warnings-as-errors
export REPORTS_STRICT=1
check "Owned targets strict, path dependency can warn" pass 'Test run with 1 test .*passed' swift test
grep -Em1 'warning: .*Helper warning' "$work/log"
check "A stale filter" pass 'No matching test cases were run|Test run with 0 tests' swift test --skip-build --filter missingExample

echo '#warning("Own test warning")' > Tests/ReportsTests/Warning.swift
check "Test warning in CI" fail 'error: .*Own test warning' swift test
rm Tests/ReportsTests/Warning.swift
echo '#warning("Own source warning")' > Sources/Reports/Warning.swift
check "Source warning in CI" fail 'error: .*Own source warning' swift test
check "Same source on a regular build" pass 'warning: .*Own source warning' env REPORTS_STRICT=0 swift test
rm Sources/Reports/Warning.swift

cat >> Sources/Reports/Title.swift <<'SWIFT'
#if !DEBUG
#error("Release-only failure")
#endif
SWIFT
check "Debug only" pass 'Test run with 1 test .*passed' swift test
check "Shipping configuration" fail 'error: .*Release-only failure' swift build -c release

#!/bin/bash
# Run with Swift 6.4 on macOS (full Xcode) or Linux. No package dependencies.
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
compiler=(swiftc)
if [[ "$(uname -s)" == Darwin ]]; then
  # Select the SDK so the compiler can find Xcode's SwiftUI macros.
  compiler=(xcrun --sdk macosx swiftc)
fi
"${compiler[@]}" --version
flags=(-swift-version 6 -enable-upcoming-feature ApproachableConcurrency -warnings-as-errors)
samples=(
  FirstTen LanguageChoices CurrentAndChanges OrderedCallbacks LocalFailure LatestSearch
  ReviewedEdit
  DeferredCommands ReadingState ImportProgress BackupState
)
for mode in -Onone -O; do
  for sample in "${samples[@]}"; do
    files=("$sample.swift")
    if [[ "$sample" == BackupState ]]; then
      if [[ $(uname -s) != Darwin ]]; then
        echo "Skipping the Apple backup and SwiftUI examples on this host."
        continue
      fi
      files+=(SharedBackupPanel.swift)
    fi
    echo "$mode $sample"
    "${compiler[@]}" "${flags[@]}" -parse-as-library "$mode" "${files[@]}" -o "$work/$sample"
    perl -e 'alarm 20; exec @ARGV or die $!' "$work/$sample"
  done
done

"${compiler[@]}" "${flags[@]}" -c CheckIsolation.swift -o "$work/value.o"
if "${compiler[@]}" "${flags[@]}" -D REFERENCE -c CheckIsolation.swift -o "$work/reference.o" >"$work/diagnostic" 2>&1; then
  echo "Unexpectedly accepted a shared mutable draft." >&2
  exit 1
fi
grep -m1 'non-Sendable.*Draft.*actor-isolated' "$work/diagnostic" || { cat "$work/diagnostic"; exit 1; }
echo "Rejected the mutable reference as expected."

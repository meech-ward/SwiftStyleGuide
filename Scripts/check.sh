#!/bin/bash
# The same checks run in a checkout or an extracted guide.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [[ $(uname -s) == Darwin ]]; then
  # Respect the caller's selection without changing the machine's default.
  export DEVELOPER_DIR="${DEVELOPER_DIR:-$(xcode-select -p)}"
  if ! xcodebuild -version >/dev/null 2>&1; then
    echo "Select full Xcode. For example, set DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer." >&2
    exit 1
  fi
fi
swift --version | tee "$work/version"
grep -Eq 'Swift version 6\.4([. ]|$)' "$work/version" || {
  echo "The example baseline is Swift 6.4. See the toolchain review in REVIEW.md." >&2
  exit 1
}
if [[ $(uname -s) == Darwin ]] || command -v python3 >/dev/null; then
  python3 Scripts/check-links.py
else
  echo "Skipping local Markdown links on Linux without Python. The Mac job checks them."
fi
cmp .swift-format Examples/PrintStudio/.swift-format
for script in Scripts/*.sh Examples/*.sh; do bash -n "$script"; done
studio=Examples/PrintStudio
files=(Examples/*.swift "$studio/Package.swift" "$studio/Sources" "$studio/Tests")
swift format lint --strict --configuration .swift-format --recursive "${files[@]}"
# Format only disposable copies. The intentionally unformatted .swift.in stays untouched.
mkdir "$work/format"
cp -R "${files[@]}" "$work/format"
swift format format --configuration .swift-format --recursive --in-place "$work/format"
for file in "${files[@]}"; do
  diff -ru "$file" "$work/format/$(basename "$file")"
done

bash Examples/CheckExamples.sh
# PrintStudio has no external dependencies. All compiler warnings here are ours.
options=(--package-path "$studio" --scratch-path "$work/studio" -j 2 -Xswiftc -warnings-as-errors)
swift test "${options[@]}" 2>&1 | tee "$work/tests"
grep -Eq 'Test run with ([5-9]|[1-9][0-9]+) tests .*passed' "$work/tests" || {
  echo "Expected at least the five documented PrintStudio tests." >&2
  exit 1
}
swift run "${options[@]}" -c release KioskDemo | tee "$work/demo"
grep -Fxq 'Calling ticket 2: ben' "$work/demo"

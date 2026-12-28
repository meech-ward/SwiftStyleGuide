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
sh Scripts/check-skill.sh
cmp .swift-format Examples/PrintStudio/.swift-format
for script in Scripts/*.sh Examples/*.sh; do bash -n "$script"; done
studio=Examples/PrintStudio
files=(Examples/*.swift "$studio/Package.swift" "$studio/Sources" "$studio/Tests")
swift format lint --strict --configuration .swift-format --recursive "${files[@]}"
# Preserve paths so two packages can have files with the same name.
for file in "${files[@]}"; do
  mkdir -p "$work/$(dirname "$file")"
  cp -R "$file" "$work/$file"
done
swift format format --configuration .swift-format --recursive --in-place "$work/Examples"
for file in "${files[@]}"; do
  diff -ru "$file" "$work/$file"
done

# Reuse the disposable package to exercise the guide excerpts alongside PrintStudio.
readme="$work/$studio/Tests/PrintStudioTests/README.swift"
if [[ $(uname -s) == Darwin ]] || command -v python3 >/dev/null; then
  python3 Scripts/check-docs.py --readme-tests "$readme"
else
  echo "Skipping Markdown and excerpt checks on Linux without Python. The Mac job checks them."
fi
bash Examples/CheckExamples.sh
# PrintStudio has no external dependencies. All compiler warnings here are ours.
options=(--package-path "$work/$studio" -j 1 -Xswiftc -warnings-as-errors)
swift test "${options[@]}" --disable-xctest --xunit-output "$work/tests.xml"
# A different passing test cannot stand in for the examples we advertise.
if [[ -f "$readme" ]]; then
  python3 - "$work"/tests*.xml <<'PY'
import sys
import xml.etree.ElementTree as ET

required = {
    "aLateLeaveFromAnOldScreenKeepsTheNewPlace", "aTicketFromAnotherDeskCannotRemoveTheSameMembersNewPlace",
    "cleanupRemovesOnlyExpiredPages", "onlySeparateReadsCanMixBatches",
}
for report in sys.argv[1:]:
    for case in ET.parse(report).iter("testcase"):
        if case.find("skipped") is None:
            required.discard(case.attrib["name"].split("(")[0])
if required:
    raise SystemExit("Missing or skipped examples: " + ", ".join(sorted(required)))
PY
else
  grep -q '<testcase ' "$work"/tests*.xml || { echo "No PrintStudio tests ran." >&2; exit 1; }
fi
swift run "${options[@]}" -c release KioskDemo | tee "$work/demo"
grep -Fxq 'Calling ticket 2: ben' "$work/demo"

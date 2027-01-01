#!/bin/sh
# Exercise the installed helper against a disposable local main branch.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
work=$(cd "$work" && pwd -P)
export HOME="$work" XDG_CACHE_HOME="$work/cache with spaces"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$work/gitconfig" GIT_ALLOW_PROTOCOL=file
unset SAM_SWIFT_GUIDE GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
git config --file "$GIT_CONFIG_GLOBAL" "url.file://$work/source.insteadOf" https://github.com/meech-ward/SwiftStyleGuide.git
git init --quiet -b main "$work/source"
cp -R AGENTS.md APPLE.md STYLE_GUIDE.md .swift-format Swift "$work/source/"
cp -R skills/sam-swift "$work/installed"
cmp LICENSE "$work/installed/LICENSE"
cd "$work/source"
git config user.name Fixture
git config user.email fixture@example.invalid
git add .
git commit -qm first

guide() { sh "$work/installed/scripts/guide.sh"; }
cache=$XDG_CACHE_HOME/sam-swift
# A concurrent first load may create two copies. Both readers must get a complete revision.
guide > "$work/one" &
first=$!
guide > "$work/two"
wait "$first"
for file in one two; do
  path=$(cat "$work/$file")
  test "${path##*/}" = "$(git rev-parse HEAD)"
  cmp STYLE_GUIDE.md "$path/STYLE_GUIDE.md"
done
before=$(guide)

# An interrupted download must never stall the next task or change an existing reader.
mkdir "$cache/refresh.lock" "$cache/copy.interrupted"
printf '\nNew preference.\n' >> STYLE_GUIDE.md
git commit -qam second
after=$(guide)
cmp STYLE_GUIDE.md "$after/STYLE_GUIDE.md"
git show HEAD~1:STYLE_GUIDE.md | cmp - "$before/STYLE_GUIDE.md"

# A damaged cache entry can be downloaded again, even at the same revision.
mv "$after/Swift" "$work/damaged"
repaired=$(guide)
cmp Swift/ValuesAndFunctions.md "$repaired/Swift/ValuesAndFunctions.md"

# Reject a partial update. A bad explicit override must fail instead of reading upstream.
mv .swift-format "$work/missing"
git commit -qam incomplete
test "$(guide 2> "$work/warning")" = "$repaired"
test -s "$work/warning"
if (SAM_SWIFT_GUIDE="$PWD" guide) > "$work/path" 2> "$work/error"; then exit 1; fi
test ! -s "$work/path"
git restore --source=HEAD~1 .swift-format

# Losing the remote preserves the last good copy. A local guide also works with no cache.
cd "$work"
mv source 'my guide'
test "$(guide 2> warning)" = "$repaired"
test -s warning
if (XDG_CACHE_HOME="$work/empty" guide) > path 2> error; then exit 1; fi
test ! -s path
test -s error
# A file in place of a directory works even on CI hosts running as root.
: > unavailable
export XDG_CACHE_HOME="$work/unavailable"
if guide > path 2> error; then exit 1; fi
test ! -s path
grep -q SAM_SWIFT_GUIDE error
test "$(SAM_SWIFT_GUIDE="$work/my guide" guide)" = "$work/my guide"
echo 'Verified concurrent loads, recovery, offline use and local overrides.'

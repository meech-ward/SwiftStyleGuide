#!/bin/sh
# Return one complete directory on stdout. A refresh never changes a reader's files.
set -eu
unset CDPATH GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_TERMINAL_PROMPT=0
umask 077

complete() {
  for file in AGENTS.md STYLE_GUIDE.md APPLE.md Swift/ValuesAndFunctions.md \
    Swift/ProtocolsAndDependencies.md .swift-format; do
    [ -f "$1/$file" ] && [ -s "$1/$file" ] && [ -r "$1/$file" ] || return 1
  done
}

if [ -n "${SAM_SWIFT_GUIDE:-}" ]; then
  complete "$SAM_SWIFT_GUIDE" || { echo "Incomplete guide at $SAM_SWIFT_GUIDE" >&2; exit 1; }
  cd "$SAM_SWIFT_GUIDE" && pwd -P
  exit
fi

url=https://github.com/meech-ward/SwiftStyleGuide.git
cache=${XDG_CACHE_HOME:-"$HOME/.cache"}/sam-swift
if ! mkdir -p "$cache" 2>/dev/null || ! cd "$cache"; then
  echo "Cannot open the guide cache at $cache. Set SAM_SWIFT_GUIDE to a local copy." >&2
  exit 1
fi

# A regular file points to a finished snapshot. Ignore partial or damaged copies.
cached() {
  entry=$(cat current 2>/dev/null) || return 1
  case "$entry" in copy.*/?*) ;; *) return 1 ;; esac
  complete "$entry" && git --no-optional-locks -C "$entry" diff --quiet HEAD -- || return 1
  printf '%s/%s\n' "$PWD" "$entry"
}

remote() {
  git -c http.lowSpeedLimit=1 -c http.lowSpeedTime=15 "$@"
}

refresh() {
  head=$(remote ls-remote --exit-code "$url" refs/heads/main) || return 1
  revision=${head%%[[:space:]]*}
  if path=$(cached) && [ "${path##*/}" = "$revision" ]; then
    printf '%s\n' "$path"
    return 0
  fi

  # No shared writer lock. Even a killed download leaves the previous pointer intact.
  stage=$(mktemp -d copy.XXXXXXXX) || return 1
  # An incomplete clone can contain read-only Git objects. Never prompt on cleanup.
  trap 'rm -rf "./${stage:?}"' EXIT
  trap 'exit 1' HUP INT TERM
  remote clone --quiet --branch main --single-branch --depth 1 --no-tags "$url" "$stage/files" || return 1
  complete "$stage/files" || { echo "Downloaded guide is incomplete." >&2; return 1; }
  # main can move between the two Git calls. Use the revision actually checked out.
  revision=$(git -C "$stage/files" rev-parse HEAD) || return 1
  entry=$stage/$revision
  mv "$stage/files" "$entry" || return 1
  printf '%s\n' "$entry" > "$stage/next" || return 1
  trap - EXIT
  mv -f "$stage/next" current || return 1
  printf '%s/%s\n' "$PWD" "$entry"
}

if refresh; then
  exit 0
elif path=$(cached); then
  echo "Cannot refresh SwiftStyleGuide. Using cached revision ${path##*/}." >&2
  printf '%s\n' "$path"
else
  echo "No complete guide available. Check Git and cache access or set SAM_SWIFT_GUIDE to a local copy." >&2
  exit 1
fi

#!/bin/bash
# Brings upstream Yab into SOB: mirrors upstream/main into main, merges it
# into sob, checks the hooks, builds, checks the app is still SOB, runs
# SOB's tests, and reports what came in and what of it touches SOB.
#
#   scripts/sob/sync.sh [--no-build] [--no-push]
#
#   --no-build  skip the build, the plist check and the tests
#   --no-push   don't push main to origin
#
# On success it prints "range: <old>..<new>", "from upstream:" and
# "touches SOB:" (read by the sob-sync skill), or "already up to date".
set -euo pipefail

BUILD=1 PUSH=1
for arg in "$@"; do
  case "$arg" in
    --no-build) BUILD=0 ;;
    --no-push) PUSH=0 ;;
    *) echo "usage: scripts/sob/sync.sh [--no-build] [--no-push]" >&2; exit 2 ;;
  esac
done

die() { echo "sync: $*" >&2; exit 1; }

cd "$(git rev-parse --show-toplevel)"

branch="$(git symbolic-ref --short -q HEAD || true)"
[ "$branch" = sob ] || die "sync runs on the sob branch; you are on ${branch:-a detached HEAD}. Run: git switch sob"
[ -z "$(git status --porcelain)" ] || die "uncommitted changes; commit or stash them first."
git remote get-url upstream > /dev/null 2>&1 \
  || die "no upstream remote. Add it: git remote add upstream https://github.com/yetanotherbrowser/yab.git"

echo "fetching upstream…"
git fetch -q upstream
# Only fast-forwards: if upstream's history was rewritten this refuses, and
# sob is never touched.
git fetch -q . upstream/main:main 2> /dev/null \
  || die "main can't fast-forward to upstream/main (did upstream rewrite its history?). sob is untouched."

if [ "$PUSH" = 1 ]; then
  git push -q origin main || die "couldn't push main to origin."
fi

# Where sob stood before upstream came in. Kept in .git until a run gets to
# the report, so a run that stops after the merge (a conflict, a failed
# check) still reports the whole range the next time.
base_file="$(git rev-parse --git-path sob-sync-base)"
before=""
[ -f "$base_file" ] && before="$(cat "$base_file")"
if [ -z "$before" ] || ! git merge-base --is-ancestor "$before" HEAD 2> /dev/null; then
  before="$(git rev-parse HEAD)"
  echo "$before" > "$base_file"
fi
if ! git merge -q --no-edit main > /dev/null 2>&1; then
  conflicted="$(git diff --name-only --diff-filter=U)"
  [ -n "$conflicted" ] || die "merging main into sob failed."
  echo "conflicts:"
  echo "$conflicted" | sed 's/^/  /'
  echo "Resolve them (keep upstream's change, re-apply the SOB line), then:"
  echo "  scripts/sob/hooks.sh && git commit --no-edit && scripts/sob/sync.sh"
  exit 1
fi
after="$(git rev-parse HEAD)"

scripts/sob/hooks.sh

if [ "$BUILD" = 1 ]; then
  ./build.sh
  plist=build/SOB.app/Contents/Info.plist
  id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist" 2> /dev/null || true)"
  data="$(/usr/libexec/PlistBuddy -c 'Print :YabDataName' "$plist" 2> /dev/null || true)"
  [ "$id" = io.github.sophialittlejohn.sob.dev ] || die "the built app's bundle id is '$id', not SOB's. Check the SOB hooks in build.sh."
  [ "$data" = "Yab SOB" ] || die "the built app's data folder is '$data', not 'Yab SOB'. Check the SOB hooks in build.sh."
  swift test --filter SOB
fi

if [ "$before" = "$after" ]; then
  rm -f "$base_file"
  echo "already up to date"
  exit 0
fi

echo "range: $before..$after"
echo "from upstream:"
git log --no-merges --format='  %h %s' "$before..$after"

# Hooked files, from SOB.md's Hooks table.
hooked="$(awk -F'|' '
  /^## / { inside = ($0 ~ /^## Hooks[[:space:]]*$/); next }
  inside && /^\|[[:space:]]*`/ { p = $2; gsub(/[[:space:]`]/, "", p); print p }' SOB.md)"

touches=""
for commit in $(git log --no-merges --format=%h "$before..$after"); do
  hit="$(git diff-tree --no-commit-id --name-only -r "$commit" | grep -Fx -f <(echo "$hooked") | paste -sd, - | sed 's/,/, /g' || true)"
  [ -z "$hit" ] || touches="$touches  $(git log -1 --format='%h %s' "$commit") ($hit)"$'\n'
done
if [ -z "$touches" ]; then
  echo "touches SOB: none"
else
  echo "touches SOB:"
  printf '%s' "$touches"
fi
rm -f "$base_file"

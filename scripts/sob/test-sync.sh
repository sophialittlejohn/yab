#!/bin/bash
# Tests for scripts/sob/sync.sh. Each case builds throwaway repos: a bare
# "upstream", a bare "origin" (the fork on GitHub), a clone of them with a
# sob branch, and a scratch clone of upstream to land new upstream commits.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
FAILED=0
SCRATCH="$(mktemp -d)"
trap 'rm -rf "$SCRATCH"' EXIT

# Keep the user's own git config (signing, hooks) out of the test repos.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com

APP_LINES=$'one\ntwo\nthree\nfour\nfive\nsix\nseven\neight\nnine'

# setup <case>: makes the repos; sets UP (scratch upstream clone), WORK
# (the fork clone, on sob) and ORIGIN (the bare fork).
setup() {
  local base="$SCRATCH/$1"
  mkdir -p "$base"
  git init -q --bare -b main "$base/upstream.git"
  git init -q --bare -b main "$base/origin.git"
  UP="$base/up" WORK="$base/work" ORIGIN="$base/origin.git"

  git clone -q "$base/upstream.git" "$UP" 2>/dev/null
  git -C "$UP" checkout -q -b main 2>/dev/null || true
  printf '%s\n' "$APP_LINES" > "$UP/App.swift"
  echo other > "$UP/Other.swift"
  git -C "$UP" add -A && git -C "$UP" commit -q -m "upstream: first"
  git -C "$UP" push -q origin main

  git clone -q "$base/upstream.git" "$WORK"
  git -C "$WORK" remote rename origin upstream
  git -C "$WORK" remote add origin "$ORIGIN"
  git -C "$WORK" push -q origin main
  git -C "$WORK" switch -q -c sob
  mkdir -p "$WORK/scripts/sob"
  cp "$HERE/hooks.sh" "$WORK/scripts/sob/hooks.sh"
  cp "$HERE/sync.sh" "$WORK/scripts/sob/sync.sh" 2>/dev/null || true
  printf '%s\n' "# SOB" "" "## Hooks" "" "| File | Hooks | What for |" "|---|---|---|" \
    '| `App.swift` | 1 | test hook |' "" "## Features" "" "None yet." > "$WORK/SOB.md"
  sed -i '' 's|^two$|two() // SOB hook|' "$WORK/App.swift"
  git -C "$WORK" add -A && git -C "$WORK" commit -q -m "sob: setup"
}

# upstream_commit <message> <file> <sed-expression>: lands a commit upstream.
upstream_commit() {
  sed -i '' "$3" "$UP/$2"
  git -C "$UP" commit -q -am "$1"
  git -C "$UP" push -q origin main
}

# sync [flags...]: runs sync.sh in WORK; sets OUT and RC.
sync() {
  set +e
  OUT="$(cd "$WORK" && bash scripts/sob/sync.sh --no-build "$@" 2>&1)"
  RC=$?
  set -e
}

pass() { echo "PASS $1"; }
fail() { echo "FAIL $1: $2"; echo "$OUT" | sed 's/^/    /'; FAILED=1; }
has() { [[ "$OUT" == *"$1"* ]]; }
rev() { git -C "$1" rev-parse "$2"; }

c="clean merge"; setup clean
upstream_commit "upstream: tweak other" Other.swift 's/other/other2/'
sync
if [ "$RC" = 0 ] && [ "$(rev "$WORK" main)" = "$(rev "$WORK" upstream/main)" ] \
  && git -C "$WORK" merge-base --is-ancestor upstream/main sob \
  && [ "$(rev "$ORIGIN" main)" = "$(rev "$WORK" upstream/main)" ] \
  && has "range: " && has "from upstream:" && has "upstream: tweak other"; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="touches SOB"; setup touches
upstream_commit "upstream: change app" App.swift 's/^eight$/EIGHT/'
upstream_commit "upstream: change other" Other.swift 's/other/other2/'
sync
touches="$(echo "$OUT" | sed -n '/^touches SOB:/,$p')"
if [ "$RC" = 0 ] && [[ "$touches" == *"upstream: change app (App.swift)"* ]] \
  && [[ "$touches" != *"upstream: change other"* ]]; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="touches nothing"; setup nothing
upstream_commit "upstream: change other" Other.swift 's/other/other2/'
sync
if [ "$RC" = 0 ] && has "touches SOB: none"; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="no-push"; setup nopush
before="$(rev "$ORIGIN" main)"
upstream_commit "upstream: change other" Other.swift 's/other/other2/'
sync --no-push
if [ "$RC" = 0 ] && [ "$(rev "$ORIGIN" main)" = "$before" ]; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="up to date"; setup uptodate
sync
if [ "$RC" = 0 ] && has "already up to date" && ! has "range:"; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="dirty tree"; setup dirty
upstream_commit "upstream: change other" Other.swift 's/other/other2/'
before="$(rev "$WORK" main)"
echo change >> "$WORK/Other.swift"
sync
if [ "$RC" != 0 ] && has "uncommitted changes" && [ "$(rev "$WORK" main)" = "$before" ]; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="wrong branch"; setup wrong
git -C "$WORK" switch -q -c feature
sync
if [ "$RC" != 0 ] && has "runs on the sob branch"; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="no upstream"; setup noupstream
git -C "$WORK" remote remove upstream
sync
if [ "$RC" != 0 ] && has "git remote add upstream"; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="rewritten upstream"; setup rewritten
before="$(rev "$WORK" sob)"
git -C "$UP" checkout -q --orphan fresh
git -C "$UP" commit -q -m "upstream: new history"
git -C "$UP" push -q --force origin fresh:main
sync
if [ "$RC" != 0 ] && has "can't fast-forward" && [ "$(rev "$WORK" sob)" = "$before" ]; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="conflict"; setup conflict
upstream_commit "upstream: rename two" App.swift 's/^two$/TWO/'
sync
conflicts="$(echo "$OUT" | sed -n '/^conflicts:/,$p')"
if [ "$RC" = 1 ] && [[ "$conflicts" == *"App.swift"* ]] && [ -f "$WORK/.git/MERGE_HEAD" ]; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="report after a conflict"; setup afterconflict
upstream_commit "upstream: rename two" App.swift 's/^two$/TWO/'
sync
printf '%s\n' "one" "two() // SOB hook" "three" "four" "five" "six" "seven" "eight" "nine" > "$WORK/App.swift"
git -C "$WORK" add App.swift && git -C "$WORK" commit -q --no-edit
sync
if [ "$RC" = 0 ] && has "range: " && ! has "already up to date" \
  && [[ "$OUT" == *"upstream: rename two (App.swift)"* ]]; then pass "$c"; else fail "$c" "rc=$RC"; fi

c="report after a failed check"; setup afterfail
upstream_commit "upstream: marks other" Other.swift 's/other/other() \/\/ SOB hook/'
sync
first_rc="$RC"
sed -i '' 's/^| `App.swift` | 1 | test hook |$/&\
| `Other.swift` | 1 | test hook |/' "$WORK/SOB.md"
git -C "$WORK" commit -q -am "sob: list the new hook"
sync
if [ "$first_rc" != 0 ] && [ "$RC" = 0 ] && has "range: " && ! has "already up to date" \
  && has "upstream: marks other"; then pass "$c"; else fail "$c" "first rc=$first_rc rc=$RC"; fi

exit "$FAILED"

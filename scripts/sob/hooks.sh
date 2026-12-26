#!/bin/bash
# Checks that every "SOB hook" marker in Yab's files is listed in SOB.md's
# Hooks table, with the right count, and that nothing listed has gone.
#
#   scripts/sob/hooks.sh [repo-root]
#
# Exit 0: "hooks: N in M files, ledger agrees". Exit 1: one line per
# difference, "missing: <file> (ledger N, found K)" or "unlisted: <file> (K)".
set -euo pipefail

ROOT="${1:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)}"
cd "$ROOT"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Markers in Yab's files, as "path count". SOB's own files talk about the
# marker without being hooks, so they are left out.
set +e
git grep --untracked -c -I 'SOB hook' -- . \
  ':!SOB.md' ':!docs' ':!scripts/sob' ':!.claude/skills/sob-sync' \
  ':!Sources/Fast/SOB' ':!Tests/FastTests/SOB' > "$WORK/grep"
rc=$?
set -e
[ "$rc" -le 1 ] || { echo "hooks: git grep failed" >&2; exit 2; }
awk -F: '{ c = $NF; sub(/:[0-9]+$/, ""); print $0 " " c }' "$WORK/grep" | sort > "$WORK/found"

# The ledger: rows of the "## Hooks" table, | `path` | count | what for |.
[ -f SOB.md ] || { echo "hooks: no SOB.md in $ROOT" >&2; exit 2; }
awk -F'|' '
  /^## / { inside = ($0 ~ /^## Hooks[[:space:]]*$/); next }
  inside && /^\|[[:space:]]*`/ {
    path = $2; gsub(/[[:space:]`]/, "", path)
    count = $3; gsub(/[[:space:]]/, "", count)
    print path " " count
  }' SOB.md | sort > "$WORK/ledger"

cut -d' ' -f1 "$WORK/found" "$WORK/ledger" | sort -u > "$WORK/paths"

problems=0
while read -r path; do
  [ -n "$path" ] || continue
  found="$(awk -v p="$path" '$1 == p { print $2 }' "$WORK/found")"
  listed="$(awk -v p="$path" '$1 == p { print $2 }' "$WORK/ledger")"
  if [ -z "$listed" ]; then
    echo "unlisted: $path (${found:-0})"; problems=1
  elif [ "${found:-0}" != "$listed" ]; then
    echo "missing: $path (ledger $listed, found ${found:-0})"; problems=1
  fi
done < "$WORK/paths"

[ "$problems" = 0 ] || exit 1
total="$(awk '{ s += $2 } END { print s + 0 }' "$WORK/found")"
files="$(wc -l < "$WORK/found" | tr -d ' ')"
echo "hooks: $total in $files files, ledger agrees"

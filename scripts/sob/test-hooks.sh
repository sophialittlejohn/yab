#!/bin/bash
# Tests for scripts/sob/hooks.sh: each case builds a throwaway git repo,
# runs the checker there, and checks its exit code and output.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
HOOKS="$HERE/hooks.sh"
FAILED=0
SCRATCH="$(mktemp -d)"
trap 'rm -rf "$SCRATCH"' EXIT

# repo <name>: a fresh repo with hooks.sh copied in; prints its path.
repo() {
  local dir="$SCRATCH/$1"
  mkdir -p "$dir/scripts/sob"
  git -C "$dir" init -q
  cp "$HOOKS" "$dir/scripts/sob/hooks.sh" 2>/dev/null || true
  echo "$dir"
}

# ledger <dir> <rows...>: writes SOB.md with a Hooks table of the given rows.
ledger() {
  local dir="$1"; shift
  {
    echo "# SOB"
    echo
    echo "## Hooks"
    echo
    echo "| File | Hooks | What for |"
    echo "|---|---|---|"
    for row in "$@"; do echo "$row"; done
    echo
    echo "## Features"
    echo
    echo "None yet."
  } > "$dir/SOB.md"
}

# write <dir> <path> <content>: writes a file, making folders.
write() { mkdir -p "$(dirname "$1/$2")"; printf '%s\n' "$3" > "$1/$2"; }

# check <case> <dir> <want-exit> <want-substring>
check() {
  local name="$1" dir="$2" want_rc="$3" want="$4" out rc
  git -C "$dir" add -A >/dev/null 2>&1
  set +e
  out="$(bash "$dir/scripts/sob/hooks.sh" "$dir" 2>&1)"
  rc=$?
  set -e
  if [ "$rc" = "$want_rc" ] && [[ "$out" == *"$want"* ]]; then
    echo "PASS $name"
  else
    echo "FAIL $name (exit $rc, want $want_rc; output: $out)"
    FAILED=1
  fi
}

d="$(repo agrees)"
write "$d" Sources/Fast/App.swift $'a() // SOB hook\nb() // SOB hook'
ledger "$d" '| `Sources/Fast/App.swift` | 2 | launch and menu |'
check "agrees" "$d" 0 "ledger agrees"

d="$(repo mixed)"
write "$d" build.sh 'NAME=SOB # SOB hook'
write "$d" CLAUDE.md 'Read @SOB.md. <!-- SOB hook -->'
ledger "$d" '| `build.sh` | 1 | name |' '| `CLAUDE.md` | 1 | agent rules |'
check "mixed syntax" "$d" 0 "ledger agrees"

d="$(repo dropped)"
write "$d" Sources/Fast/App.swift 'a() // SOB hook'
ledger "$d" '| `Sources/Fast/App.swift` | 2 | launch and menu |'
check "dropped" "$d" 1 "missing: Sources/Fast/App.swift (ledger 2, found 1)"

d="$(repo deleted)"
write "$d" Sources/Fast/App.swift 'plain()'
ledger "$d" '| `Sources/Fast/Gone.swift` | 1 | old hook |'
check "deleted file" "$d" 1 "missing: Sources/Fast/Gone.swift (ledger 1, found 0)"

d="$(repo unlisted)"
write "$d" Sources/Fast/Tab.swift 'x() // SOB hook'
ledger "$d"
check "unlisted" "$d" 1 "unlisted: Sources/Fast/Tab.swift (1)"

d="$(repo own)"
write "$d" docs/notes.md 'mentions SOB hook'
write "$d" scripts/sob/extra.sh '# SOB hook'
write "$d" .claude/skills/sob-sync/SKILL.md 'SOB hook'
write "$d" Sources/Fast/SOB/SOBHooks.swift '// SOB hook'
write "$d" Tests/FastTests/SOB/SOBHooksTests.swift '// SOB hook'
ledger "$d"
check "own files ignored" "$d" 0 "ledger agrees"

exit "$FAILED"

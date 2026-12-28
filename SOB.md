# SOB

SOB is Sophia's browser, built from [Yab](https://github.com/yetanotherbrowser/yab).
Yab stays the base: SOB takes every upstream fix and feature, and adds its
own features on top. SOB adds; it never rewrites how Yab works.

This file is for people and agents alike. Read it before changing anything
in this fork. The design behind it:
`docs/superpowers/specs/2026-12-26-sob-fork-design.md`.

## Branches

- `main` is an exact copy of upstream's `main`. Never commit to it.
- `sob` is SOB itself: the branch you build, use and work on. Bigger
  features can get their own branch off `sob` and merge back.

## Where SOB's things go

| What | Where |
|---|---|
| Swift code | `Sources/Fast/SOB/` (compiled into the app, sees every Yab type) |
| Tests | `Tests/FastTests/SOB/`, types named `SOB…Tests` |
| Fork scripts | `scripts/sob/` |
| The sync skill | `.claude/skills/sob-sync/` |

Every SOB type and top-level name starts with `SOB`, so a type upstream adds
later can't clash with ours. Prefer adding to overriding: new views, new
commands, new settings sections, `extension`s of Yab's types.

## Hooks

A hook is the only kind of edit SOB makes to a Yab file: a **single line**
that ends with the marker `SOB hook` in that file's comment syntax
(`// SOB hook`, `# SOB hook`, `<!-- SOB hook -->`). In Swift it calls a
static function on `SOBHooks` (`Sources/Fast/SOB/SOBHooks.swift`). Add a hook
only when a feature needs one, and add its row here in the same commit.
`scripts/sob/hooks.sh` checks this table against the markers in the code.

| File | Hooks | What for |
|---|---|---|
| `build.sh` | 4 | SOB's name, bundle id and data folder. Also adds `${DATA_NAME_KEY:-}` to the Info.plist heredoc (unmarkable; sync.sh checks the built plist) |
| `CLAUDE.md` | 1 | Points agents at SOB.md |
| `Sources/Fast/Prefs.swift` | 1 | Tabless window: SOB's defaults and the column put away at launch (SOBTabless) |
| `Sources/Fast/SpaceLook.swift` | 1 | Glass look: the Glass backgrounds as a row under Yab's presets in the Look card (SOBGlassRow) |
| `Sources/Fast/App.swift` | 2 | Glass look: the pill over each page (SOBPill); ⌘K's Command Bar menu item (SOBCommandBar) |
| `Sources/Fast/Browser.swift` | 1 | Command bar: matching open tabs lead what you type (SOBCommandBar.tabsFirst) |
| `Sources/Fast/FieldPlaces.swift` | 2 | Command bar: the All Tabs folder under Recent Tabs, and taking its row (SOBCommandBar) |
| `Sources/Fast/Omnibox.swift` | 3 | Command bar: the All Tabs folder's mark, its Show/Hide, and → ← to unfold and fold it (SOBCommandBar) |

## Features

Every SOB feature ships with tests in `Tests/FastTests/SOB/` and a line here.
The tests are what let a sync catch an upstream change that still compiles
but breaks SOB.

- **Command bar** (SOBCommandBar): ⌘K and ⌘T open Yab's Full field on Recent Tabs, with an All Tabs folder (Return or → unfolds, ← folds); typing, matching tabs lead, with a folder for more. Spec: docs/superpowers/specs/2026-12-27-sob-command-bar-design.md
- **Tabless window** (SOBTabless): tabs in a column by default, Yab's Full field; the column put away at each launch, ⌘S brings it back. Spec: docs/superpowers/specs/2026-12-26-sob-tabless-window-design.md
- **Glass look** (SOBGlass, SOBPill): Glass's backgrounds as a row in the Look card; the pill over the page. Spec: docs/superpowers/specs/2026-12-27-sob-glass-look-design.md

## Building and design rules

## Yab tests SOB changes on purpose

A Yab test that fails because SOB means to behave otherwise is listed here,
with the decision behind it. Any other failing Yab test is a bug.

| Test | Why it fails | Decision |
|---|---|---|
| `FieldRankTests.titleMatchesStayBelowSearchDespiteFrecency` | The open tab the words name leads the typed list, above Search; Return stays on Search | Command bar: "Tabs section on top" (Sophia, 2026-12-27) |
| `FieldRankTests.titleMatchesRespectTheConfiguredRowsUnderWords` | Same: the named tab sits above the rows under the words | Same |

Yab's `AGENTS.md` holds the build, test and design rules; they apply to SOB.
Skip what it says about the maintainers' own infrastructure (the build farm,
`./farm`, release and stand scripts): SOB doesn't use it.

- `./build.sh` builds `build/SOB.app` (bundle id
  `io.github.sophialittlejohn.sob.dev`, data in "Yab SOB").
- `swift test --filter SOB` runs SOB's tests.
- Upstream's `.claude/settings.json` runs `./design-check` after an agent
  edits a Swift file. It applies to SOB's files too, so SOB's UI stays on
  Yab's design system. Don't edit that file.

## Syncing with upstream

Run the `/sob-sync` skill in Claude Code, or `scripts/sob/sync.sh` by hand,
on `sob` with a clean tree:

```bash
scripts/sob/sync.sh            # sync, build, check, test; pushes main to origin
scripts/sob/sync.sh --no-push  # the same without pushing main
scripts/sob/sync.sh --no-build # skip build, plist check and tests
```

It fetches upstream, fast-forwards `main` to `upstream/main`, merges `main`
into `sob`, checks the hooks, builds, checks the built app is still SOB
(bundle id and data folder) and runs SOB's tests. It refuses, changing
nothing, when you're not on `sob`, the tree isn't clean, there's no
`upstream` remote, or upstream rewrote its history. On a conflict it lists
the files and leaves the merge for you to resolve. If a check fails after
the merge (hooks, build, plist, tests), the merge stays committed: fix it in
a commit and run the sync again. Until a run reaches its report, the sync
remembers where `sob` stood before the merge (`.git/sob-sync-base`), so the
rerun still reports everything that came in.

At the end it prints `range: <old>..<new>`, the commits `from upstream:`,
and `touches SOB:`, the upstream commits that changed a hooked file (or
`none`); or `already up to date`. It never pushes `sob`.

# SOB: a fork that paints on top of Yab

Status: approved by Sophia · 2026-12-26

## Intent

SOB is Sophia's own browser, built from Yab. Yab stays the base: SOB keeps
taking upstream's fixes and features (about 25 commits a week) and adds
native features on top, the way a native extension would. Syncing with
upstream should stay a routine, not a project.

## Goals

- Pull upstream into SOB often and with few or no conflicts.
- Add native SwiftUI/AppKit features with full access to Yab's internals
  (tabs, windows, settings, `YabDesign`).
- Know, at any time, exactly where SOB touches Yab's own files.

## Non-goals

- Distributing SOB to others. That needs its own icon and in-app name
  (Yab's TRADEMARKS.md); out of scope until decided.
- The iPhone and Android apps, the sync server, YabCore/CEF.
- Changing how Yab's existing features work.

## Anti-goals

- Editing Yab's logic in place. Each such edit is a future conflict.
- A sync that gets skipped because it hurts: if syncing stops, the fork has
  failed even if every feature works.

## Approaches considered

1. **SOB folder plus hooks (picked).** SOB's code lives only in new files.
   Yab's files get one-line, marked calls into SOB where a feature must
   appear. Conflicts can only happen on those lines.
2. **Edit Yab's files directly.** Fastest to start, but upstream churns the
   same files a UI change touches (`Browser.swift`, `Tab.swift`,
   `App.swift`), so conflicts grow until syncing stops.
3. **Web-level only** (Boosts, userscripts, Chrome extensions). Never
   conflicts, but can't add native UI. Kept as a complement for features
   that live inside pages.

Sophia picked 1.

## Design

### Where SOB's code lives

| What | Where | Why it can't conflict |
|---|---|---|
| Swift code | `Sources/Fast/SOB/` | SwiftPM compiles subfolders of `Sources/Fast` into the app module; upstream has no such folder |
| Tests | `Tests/FastTests/SOB/` | Same, for the `FastTests` target; named `SOB…Tests` |
| Resources (if any) | `Resources/SOB/` | Copied into the bundle by one hook line in `build.sh` |
| Fork scripts | `scripts/sob/` | New folder |
| Fork docs | `SOB.md` (root), `docs/superpowers/` | New files |

SOB code may use and `extension` any Yab type, since it is the same module.
It should prefer adding over overriding: new views, new commands, new
settings sections. Every SOB type and top-level name starts with `SOB`, so
a type upstream adds later can't collide with one of ours.

Every SOB feature ships with tests under `Tests/FastTests/SOB/`. They are
what lets a sync catch an upstream change that still compiles but breaks
SOB's behavior. `SOB.md` lists SOB's features, one line each.

Upstream's `.claude/settings.json` runs `./design-check` after an agent
edits any Swift file. It applies to SOB's files too, which keeps SOB's UI
on Yab's design system.

### Hooks

- One entry point, `Sources/Fast/SOB/SOBHooks.swift`, with a static
  function per place SOB appears (for example `SOBHooks.menuItems()`,
  `SOBHooks.settingsSections()`, `SOBHooks.didLaunch(browser:)`).
- Each touch in a Yab file is a **single line** carrying the marker
  `SOB hook` in that file's comment syntax (`// SOB hook` in Swift). In
  Swift it calls `SOBHooks`. No other edits to Yab files.
- `SOB.md` keeps the ledger: every hooked file, its marker count, and what
  the hooks are for.
- `scripts/sob/hooks.sh` greps the tree for `SOB hook` and compares it to
  the ledger, so a merge that silently dropped a hook shows up.
- Two non-Swift hooks exist from the start: the rename lines in `build.sh`
  (commit a85fb99), and one line in upstream's `CLAUDE.md` that imports
  `SOB.md`, so any agent working in the fork reads SOB's rules.

### Branches

- `main`: an exact mirror of `upstream/main`. Never committed to.
- `sob`: SOB itself, the branch you build and use. Pushed to `origin`.
- Bigger features may get their own branch off `sob`, merged back.

### Syncing with upstream

`scripts/sob/sync.sh`, run by hand (weekly, or when upstream ships
something you want):

1. Stop if the working tree isn't clean.
2. `git fetch upstream`, fast-forward `main` to `upstream/main`, push
   `main` to `origin`.
3. On `sob`, `git merge main` (a merge, not a rebase, so a conflict is
   resolved once and stays resolved).
4. On conflict: stop and list the conflicted files. They should only ever
   be hook lines or the `build.sh` rename.
5. Run `scripts/sob/hooks.sh`, then `./build.sh`, check the built app is
   still SOB (bundle id and data folder), then `swift test --filter SOB`.
6. Print what came in from upstream, and a **touches SOB** list: the
   upstream commits in the merge that changed a hooked file.

Pushing `sob` to `origin` stays a separate, deliberate step.

### The sync skill

The script catches what can be checked mechanically. What it can't see is
breakage that still compiles: upstream changes what a Yab function SOB
calls does, moves code around a hook so the hook sits in the wrong place,
or ships a feature that overlaps one of SOB's.

A Claude Code skill, `.claude/skills/sob-sync/`, covers that. It runs the
script, then reads the touches-SOB commits, the diff of every Yab symbol
SOB's code uses, and upstream's new features against SOB's feature list,
and reports each finding as fine, needs a look, or broken, with file and
line. It asks before pushing anything. The judgment lives in the skill, not
the script, so the script stays fast, predictable and free to run.

## Left to the builder

- The exact first set of hook points (menu, settings, sidebar, launch):
  add each only when a real feature needs it, not up front.
- Whether `sync.sh` also runs the full `swift test` suite (the plan says
  no: SOB's tests only).
- The features themselves; each gets its own short design.

# SOB Tabless Window Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** SOB opens with no tabs on screen and ⌘T listing your open tabs, by setting Yab's own settings from one hook.

**Architecture:** `SOBTabless` (in `Sources/Fast/SOB/`) registers defaults for Yab's field style and sidebar, and puts the column away once per launch. One hook line at the top of `Preferences.init()` calls it. No Yab behavior is changed; only its settings are.

**Tech Stack:** Swift (Swift 6 toolchain, Swift 5 language mode), Swift Testing, UserDefaults.

**Spec:** `docs/superpowers/specs/2026-12-26-sob-tabless-window-design.md`

## Global Constraints

- SOB rules from `SOB.md`: SOB code in `Sources/Fast/SOB/`, tests in `Tests/FastTests/SOB/`, type names prefixed `SOB`.
- A hook is one line in a Yab file, carrying the comment `// SOB hook`, and listed in SOB.md's Hooks table; `scripts/sob/hooks.sh` must agree.
- Defaults only where Sophia never chose: `sidebar` = true, `field.compact` = true, `field.arc` = true, written where the key is absent (not `register(defaults:)`, which is process-wide; see the ledger).
- The one forced setting: `sidebar.shut` = true, once per launch.
- Work on the `sob` branch. Commits unsigned (repo-local `commit.gpgsign=false`), messages end `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push without Sophia's okay.
- Don't edit `.claude/settings.json`; its design-check hook runs on edited Swift files and must stay clean.

## Review Focus

1. **A sync mid-session.** `SyncCenter` builds a second `Preferences()` (SyncCenter.swift:1931) and adopts it into every window. The column must not snap shut when a sync lands after Sophia opened it with ⌘S. Pinned by `onlyTheFirstPrepareShutsTheColumn` (Task 1).
2. **Yab's own unit tests.** They build `Preferences()` on the shared test suite (`Store.settings` under `Store.testing`). SOB must not change their settings, or upstream tests start failing after a sync. Pinned by the `Store.testing` guard in Task 2 and the full `swift test` run there.
3. **A choice Sophia made in Settings.** Full or Compact field style, or tabs across the top, survive relaunch. Pinned by `herFieldStyleStays` and `herStripStays` (Task 1).
4. **Registered defaults leaking between test suites.** Each test uses its own `UserDefaults(suiteName:)` and removes it after; a test reading another's registration would hide a bug. Each test asserts on its own fresh suite.
5. **The strip with the column forced shut.** With `sidebar` = false, `sidebar.shut` means nothing (Prefs.swift:386), so forcing it is harmless. `herStripStays` checks the strip stays.

---

### Task 1: SOBTabless sets the defaults

**Files:**
- Create: `Sources/Fast/SOB/SOBTabless.swift`
- Test: `Tests/FastTests/SOB/SOBTablessTests.swift`

**Interfaces:**
- Produces:
  - `enum SOBTabless`
  - `static func apply(to store: UserDefaults, firstThisLaunch: Bool)`: registers the three defaults; when `firstThisLaunch`, sets `sidebar.shut` = true.
  - `static func prepare(_ store: UserDefaults)`: the hook's entry. Calls `apply` with `firstThisLaunch` true on its first call in the process, false after (a private static flag). Does nothing while `Store.testing` (added in Task 2; Task 1 may leave it out).

- [x] **Step 1: Write the failing tests**

In `SOBTablessTests.swift`, `@testable import Fast`, `import Foundation`, `import Testing`. A helper makes a fresh suite named `"sob.tabless.test.\(UUID().uuidString)"` and removes its persistent domain when the test ends. Tests:

```swift
@Test func freshProfileGetsTheTablessWindow() {
    // apply(to: fresh, firstThisLaunch: true)
    #expect(store.bool(forKey: "sidebar") == true)
    #expect(store.bool(forKey: "sidebar.shut") == true)
    #expect(FieldStyle.read(from: store) == .arc)
}
@Test func herFieldStyleStays() {
    // for style in [FieldStyle.full, .compact]: style.save(to: store); apply(firstThisLaunch: true)
    #expect(FieldStyle.read(from: store) == style)
}
@Test func herStripStays() {
    // store.set(false, forKey: "sidebar"); apply(firstThisLaunch: true)
    #expect(store.bool(forKey: "sidebar") == false)
}
@Test func aColumnLeftOutIsShutAtLaunch() {
    // store.set(false, forKey: "sidebar.shut"); apply(firstThisLaunch: true)
    #expect(store.bool(forKey: "sidebar.shut") == true)
}
@Test func onlyTheFirstPrepareShutsTheColumn() {
    // store.set(false, forKey: "sidebar.shut"); apply(firstThisLaunch: false)
    #expect(store.bool(forKey: "sidebar.shut") == false)
    #expect(FieldStyle.read(from: store) == .arc)
}
```

- [x] **Step 2: Run the tests to verify they fail**

Run: `cd ~/Code/yab && swift test --filter SOBTablessTests 2>&1 | tail -20`
Expected: build error "cannot find 'SOBTabless' in scope".

- [x] **Step 3: Implement `SOBTabless` in `Sources/Fast/SOB/SOBTabless.swift`**

A doc comment saying what it is and pointing at the spec. `apply` uses one `store.register(defaults:)` call with the three keys, then `store.set(true, forKey: "sidebar.shut")` when `firstThisLaunch`. Keys are Yab's, as strings: they are Yab's storage names (Prefs.swift:131-144, 379-395).

- [x] **Step 4: Run the tests to verify they pass**

Run: `cd ~/Code/yab && swift test --filter SOB 2>&1 | tail -20`
Expected: all SOB tests pass (5 new and `sobFolderCompilesIntoTheApp`).

- [x] **Step 5: Run design-check on the new files**

Run: `cd ~/Code/yab && ./design-check --file Sources/Fast/SOB/SOBTabless.swift && ./design-check --file Tests/FastTests/SOB/SOBTablessTests.swift`
Expected: no findings.

- [x] **Step 6: Commit**

```bash
git add Sources/Fast/SOB/SOBTabless.swift Tests/FastTests/SOB/SOBTablessTests.swift
git commit -m "feat(sob): tabless window defaults"
```

### Task 2: The hook, the ledger and the real app

**Files:**
- Modify: `Sources/Fast/SOB/SOBTabless.swift` (the `Store.testing` guard in `prepare`)
- Modify: `Sources/Fast/Prefs.swift:1071` (one hook line, the first in `init()`)
- Modify: `SOB.md` (Hooks table, Features list)
- Modify: this plan (tick the boxes)

**Interfaces:**
- Consumes: `SOBTabless.prepare(_ store: UserDefaults)` from Task 1.

- [ ] **Step 1: Record the baseline**

Run: `cd ~/Code/yab && swift test > build/sob-test-before.log 2>&1; tail -5 build/sob-test-before.log`
Expected: a pass/fail count to compare against in Step 4 (Yab's suite may have failures of its own; they are the baseline, not findings).

- [ ] **Step 2: Add the hook and check the ledger catches it**

Add as the first line of `Preferences.init()`, before `Spaces.glazeOnce()`:
`SOBTabless.prepare(store) // SOB hook`
Add the `Store.testing` guard to `prepare` (return at once while testing).
Run: `cd ~/Code/yab && scripts/sob/hooks.sh`
Expected: exit 1, `unlisted: Sources/Fast/Prefs.swift (1)`.

- [ ] **Step 3: Update SOB.md**

Hooks table row: `` | `Sources/Fast/Prefs.swift` | 1 | Tabless window: SOB's defaults and the column put away at launch (SOBTabless) | ``. Features list: replace "None yet." with `- **Tabless window** (SOBTabless): field style Arc and tabs in a column by default; the column put away at each launch, ⌘S brings it back. Spec: docs/superpowers/specs/2026-12-26-sob-tabless-window-design.md`.
Run: `cd ~/Code/yab && scripts/sob/hooks.sh`
Expected: `hooks: 6 in 3 files, ledger agrees`.

- [ ] **Step 4: Run Yab's whole test suite**

Run: `cd ~/Code/yab && swift test > build/sob-test-after.log 2>&1; tail -5 build/sob-test-after.log`
Expected: the same count as Step 1. Any test failing here but not there is a finding against Review Focus 2.

- [ ] **Step 5: Build and check the app**

Run: `cd ~/Code/yab && ./build.sh`
Expected: `build/SOB.app` built. Then quit SOB, launch `build/SOB.app`, and check by screenshot:
- no column and no strip; the page fills the window
- ⌘T: the wide Arc bar, open tabs listed with "Switch to Tab"
- ⌘S: the column comes back; quit and relaunch: it's put away again
- `defaults read io.github.sophialittlejohn.sob.dev field.arc` prints `1` (written once, as it was absent)

- [ ] **Step 6: Commit**

```bash
git add Sources/Fast/Prefs.swift Sources/Fast/SOB/SOBTabless.swift SOB.md docs/superpowers/plans/2026-12-26-sob-tabless-window.md
git commit -m "feat(sob): hook the tabless window into Yab's settings"
```

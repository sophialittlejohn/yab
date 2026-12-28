# SOB Command Bar Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ⌘K and ⌘T open Yab's Full field on your recent tabs, and as you type, up to three matching open tabs lead the list; ⌘K stays the site's on sites that use it.

**Architecture:** One SOB file, `Sources/Fast/SOB/SOBCommandBar.swift`, with a pure list function (`tabsFirst`) and a File menu item (`menuItem`), each reached by one `// SOB hook` line in a Yab file. SOBTabless stops making Arc the default, so new profiles get Yab's Full. Nothing of Yab's ranking, keys or field drawing changes.

**Tech Stack:** Swift 6.4 toolchain, Swift 5 language mode, SwiftUI/AppKit, Swift Testing (`@Test`, `#expect`).

**Spec:** `docs/superpowers/specs/2026-12-27-sob-command-bar-design.md`

## Global Constraints

- SOB code in `Sources/Fast/SOB/`, tests in `Tests/FastTests/SOB/`; type names start `SOB`.
- Each hook is one line in a Yab file ending `// SOB hook`, listed in SOB.md's Hooks table; `scripts/sob/hooks.sh` must say the ledger agrees.
- `./design-check --file <file>` clean on every SOB Swift file touched.
- Three tabs at most lead while typing (`SOBCommandBar.leading = 3`).
- Menu item title: "Command Bar", under File › New Tab, key ⌘K.
- Commits unsigned, messages end `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **⌘K on a site that uses it** (GitHub's command palette, Slack, Linear): the site's menu opens, not the bar. Only a live check proves it (Task 3, Step 5).
2. **⌘K with the bar already open:** Yab's row actions panel, not a second bar or the bar closing. Live check (Task 3, Step 5).
3. **Return after the move:** the same row Yab chose before (`lead` by id), including when Return's row is itself a tab beyond the third. Pinned by `returnsRowIsTheSameRow` and `aFourthTabStaysPut` (Task 2).
4. **A sum's answer** ("2+2") stays first, tabs under it. Pinned by `aSumStaysFirst` (Task 2).
5. **A typed feature name** ("settings"): Yab's exact-command lift still puts it at the very top, because the hook runs before that lift. Live check (Task 2, Step 6).

---

### Task 1: Full is SOB's default field

**Files:**
- Modify: `Sources/Fast/SOB/SOBTabless.swift` (`apply`: write only `sidebar` where absent)
- Modify: `Tests/FastTests/SOB/SOBTablessTests.swift`
- Modify: `docs/superpowers/specs/2026-12-26-sob-tabless-window-design.md` (Arc → Full, lines 37, 52, 77), `SOB.md` (Tabless window feature line: "field style Full")

**Interfaces:**
- Consumes: `FieldStyle.read(from:)` (Prefs.swift:135): no `field.compact` → `.full`.
- Produces: nothing new.

- [x] **Step 1: Change the tests**
  - `freshProfileGetsTheTablessWindow`: `#expect(FieldStyle.read(from: store) == .full)` and `#expect(store.object(forKey: "field.compact") == nil)`.
  - `herFieldStyleStays`: arguments `[FieldStyle.full, .compact, .arc]`.
- [x] **Step 2: Run to verify it fails**
  Run: `swift test --filter SOBTablessTests`
  Expected: FAIL in `freshProfileGetsTheTablessWindow` (reads `.arc`).
- [x] **Step 3: In `SOBTabless.apply`, the absent-key loop covers `["sidebar"]` only;** update the type's doc comment ("the field is Arc's" → Yab's own field).
- [x] **Step 4: Run to verify it passes**
  Run: `swift test --filter SOBTablessTests`
  Expected: all pass.
- [x] **Step 5: Docs, then commit**
  ```bash
  git add Sources/Fast/SOB/SOBTabless.swift Tests/FastTests/SOB/SOBTablessTests.swift docs/superpowers/specs/2026-12-26-sob-tabless-window-design.md SOB.md
  git commit -m "feat(sob): Yab's Full field is SOB's default"
  ```

### Task 2: Matching tabs lead the typed list

**Files:**
- Create: `Sources/Fast/SOB/SOBCommandBar.swift`
- Modify: `Sources/Fast/Browser.swift` in `guess()`: one line just before the comment `// Exact feature names stay above history and web completions.` (about line 7882)
- Test: `Tests/FastTests/SOB/SOBCommandBarTests.swift`

**Interfaces:**
- Consumes: `Suggestion(key:title:url:kind:)` (History.swift), `Suggestion.Kind.open` (an open tab, "Switch to Tab"), `.sum`, `.search`, `.ask`, `.visited`; `Suggestion.id`.
- Produces: `enum SOBCommandBar { static let leading = 3; static func tabsFirst(_ list: [Suggestion], lead: Int?) -> (list: [Suggestion], lead: Int?) }`

`guess()` returns early for an empty field and for the field's places, so the hook only sees typed words.

- [ ] **Step 1: Write the failing tests.** Helper: `func row(_ key: String, _ kind: Suggestion.Kind) -> Suggestion { Suggestion(key: key, title: key, url: URL(string: "https://\(key).example"), kind: kind) }`; compare `.map(\.key)`.
  - `tabRowsLeadInTheirOrder`: `[search s, ask a, open t1, visited v, open t2]` → keys `[t1, t2, s, a, v]`.
  - `aFourthTabStaysPut`: `[search s, open t1, visited v, open t2, open t3, open t4]` → `[t1, t2, t3, s, v, t4]`.
  - `aSumStaysFirst`: `[sum 4, search s, open t1]` → `[4, t1, s]`.
  - `returnsRowIsTheSameRow`: `[search s, ask a, open t1]`, lead 0 → returned `lead` indexes `s`; with lead 2 (t1) → indexes `t1`; with lead `nil` → `nil`.
  - `noTabsNoChange`: `[search s, visited v]`, lead 0 → same keys, lead 0.
- [ ] **Step 2: Run to verify they fail**
  Run: `swift test --filter SOBCommandBarTests`
  Expected: FAIL to compile, "cannot find 'SOBCommandBar' in scope".
- [ ] **Step 3: Implement `tabsFirst`**: take the first `leading` `.open` rows in order; put them after a leading `.sum` row if there is one, else at 0; the rest keep their order; `lead` found again by the old row's `id`. Doc comment cites the spec.
- [ ] **Step 4: Run to verify they pass**
  Run: `swift test --filter SOBCommandBarTests`
  Expected: 5 pass.
- [ ] **Step 5: The hook**, in Browser.swift `guess()` before the exact-command lift:
  `(list, lead) = SOBCommandBar.tabsFirst(list, lead: lead) // SOB hook`
  Add the row to SOB.md's Hooks table (`Sources/Fast/Browser.swift` | 1 | Command bar: matching tabs lead the typed list).
  Run: `scripts/sob/hooks.sh && swift test --filter SOB`
  Expected: "ledger agrees"; all pass.
- [ ] **Step 6: Live check** (`./build.sh`, relaunch `build/SOB.app`): ⌘T, type a word one of your open tabs matches: that tab first, then the search, Ask Claude, Task for Claude. Type "settings": the Settings row is above the tabs. Escape.
- [ ] **Step 7: Commit**
  ```bash
  git add Sources/Fast/SOB/SOBCommandBar.swift Tests/FastTests/SOB/SOBCommandBarTests.swift Sources/Fast/Browser.swift SOB.md
  git commit -m "feat(sob): matching tabs lead the command bar"
  ```

### Task 3: ⌘K opens the bar

**Files:**
- Modify: `Sources/Fast/SOB/SOBCommandBar.swift` (add `menuItem`)
- Modify: `Sources/Fast/App.swift` File menu: one line after `.shortcut(.newTab)` (about line 98)
- Modify: `SOB.md` (Hooks row; Features: "Command bar" with the spec path)
- Modify: `docs/superpowers/plans/2026-12-27-sob-command-bar.md` (tick boxes)

**Interfaces:**
- Consumes: `Browser.pressNewTab()` (Browser.swift, ⌘T's own press).
- Produces: `@MainActor static func menuItem(_ browser: Browser) -> some View`: `Button("Command Bar") { browser.pressNewTab() }.keyboardShortcut("k", modifiers: .command)`.

How ⌘K reaches it (found 2026-12-27, App.swift key monitor): with the field up, the field answers ⌘K first (`fieldKey`, actions). Elsewhere Yab's keymap matches ⌘K to the field-only `.fieldActions`, calls `pageFirst` (the page gets ⌘K first and keeps it if it uses it), and `perform` returns false for field-only actions, so the key goes on to the menu.

- [ ] **Step 1: Implement `menuItem`.** A menu item has no unit test; it is checked live in Step 5.
- [ ] **Step 2: The hook**, App.swift after New Tab's `.shortcut(.newTab)`:
  `SOBCommandBar.menuItem(selected) // SOB hook`
- [ ] **Step 3: SOB.md** Hooks row (`Sources/Fast/App.swift` | 2 | … and ⌘K's Command Bar item) and the Features line.
- [ ] **Step 4: Run**
  Run: `scripts/sob/hooks.sh && swift test --filter SOB && ./design-check --file Sources/Fast/SOB/SOBCommandBar.swift`
  Expected: "ledger agrees"; all pass; design-check clean.
- [ ] **Step 5: Live check** (`./build.sh`, relaunch):
  - On a page with no ⌘K of its own (example.com): ⌘K opens the bar on Recent Tabs.
  - On github.com: ⌘K opens GitHub's command palette, not the bar.
  - Bar open, a row chosen: ⌘K shows its actions; Escape.
  - ⌘T still opens the bar; File menu shows "Command Bar ⌘K" under New Tab.
  If ⌘K never reaches the menu on a plain page, rule in the ledger and move the hook to `commands(_:key:shifted:)`'s `switch key` (App.swift), still one line.
- [ ] **Step 6: Commit**
  ```bash
  git add Sources/Fast/SOB/SOBCommandBar.swift Sources/Fast/App.swift SOB.md docs/superpowers/plans/2026-12-27-sob-command-bar.md
  git commit -m "feat(sob): ⌘K opens the command bar"
  ```

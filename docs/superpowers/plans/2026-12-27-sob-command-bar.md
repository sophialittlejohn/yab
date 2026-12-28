# SOB Command Bar Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ⌘K and ⌘T open Yab's Full field on your recent tabs, with an All Tabs folder that unfolds every open tab; as you type, up to three matching tabs lead, with a folder for more; ⌘K stays the site's on sites that use it.

**Architecture:** One SOB file, `Sources/Fast/SOB/SOBCommandBar.swift`: pure list functions (`folded`, `tabsFirst`), a per-window fold state, and a File menu item, reached by six one-line `// SOB hook`s in Yab files (FieldPlaces.swift ×3, Browser.swift, Omnibox.swift, App.swift). The rows are Yab's own kinds (`.open`; `.page("sob:tabs")` for the folder). SOBTabless stops making Arc the default, so new profiles get Yab's Full. Nothing of Yab's ranking, keys or field drawing changes.

**Tech Stack:** Swift 6.4 toolchain, Swift 5 language mode, SwiftUI/AppKit, Swift Testing (`@Test`, `#expect`).

**Spec:** `docs/superpowers/specs/2026-12-27-sob-command-bar-design.md`

## Global Constraints

- SOB code in `Sources/Fast/SOB/`, tests in `Tests/FastTests/SOB/`; type names start `SOB`.
- Each hook is one line in a Yab file ending `// SOB hook`, listed in SOB.md's Hooks table; `scripts/sob/hooks.sh` must say the ledger agrees.
- `./design-check --file <file>` clean on every SOB Swift file touched.
- Three tabs at most lead while typing (`SOBCommandBar.leading = 3`).
- Folder row: key "All Tabs" (empty bar) / "\(n) More Tabs" (typing), title the count as text, kind `.page("sob:tabs")`, `pageHeading` "Recent Tabs".
- Menu item title: "Command Bar", under File › New Tab, key ⌘K.
- Commits unsigned, messages end `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **⌘K on a site that uses it** (GitHub's palette): the site's menu, not the bar. Live (Task 5).
2. **The fold after the field goes:** reopening the bar shows it folded. Live (Task 2, Step 7), and pinned by `foldIsPerWindowAndGoesWithTheField`.
3. **Return's row folded away while typing:** never; a tab past the third that is Return's row takes the third place. Pinned by `returnsTabIsNeverFolded` (Task 3).
4. **→/← while typing in the middle of words:** the caret still moves; only the folder row (and ← on a tab under it with nothing typed) takes them. Live (Task 4).
5. **Only the folder's own kind is taken:** other `.page` rows ("setup", "mail:…") still run Yab's way. Pinned by `onlyTheFolderRowIsTaken` (Task 2).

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

### Task 2: The All Tabs folder in the empty bar

**Files:**
- Create: `Sources/Fast/SOB/SOBCommandBar.swift`
- Modify: `Sources/Fast/FieldPlaces.swift`: `quietRows()`, one line after `parts[.recent] = recent.prefix(shares[.recent] ?? 0)…` (about line 980); `takeOwn(_:)`, one line after `case .page("setup"):`'s block (about line 1279)
- Test: `Tests/FastTests/SOB/SOBCommandBarTests.swift`

**Interfaces:**
- Consumes: `Suggestion(key:title:url:kind:tab:)`, `.page(String)`, `pageHeading`; `Tab.label`, `Tab.place(_:)`, `tab.address`; `Browser.guessAgain()`, `Browser.editing` (observable).
- Produces:
  - `static let folder = "sob:tabs"`, `static func folderRow(key: String, count: Int) -> Suggestion`
  - `static func folded(shown: [Suggestion], all: [Suggestion], open: Bool) -> [Suggestion]`: shown, then the folder row when `all` has rows not in `shown` (count = all.count), then, if open, those rows.
  - Fold state: `static func isOpen(_ id: ObjectIdentifier) -> Bool`, `static func setOpen(_ open: Bool, _ id: ObjectIdentifier)`.
  - `@MainActor static func recentTabs(_ shown: [Suggestion], all: [Tab], in browser: Browser) -> [Suggestion]` (maps tabs to `.open` rows as quietRows does, calls `folded`).
  - `@MainActor static func takes(_ what: String, in browser: Browser) -> Bool`: false unless `what == folder`; flips the fold, `guessAgain()`, and on opening watches `browser.editing` once (`withObservationTracking`) to fold again when the field goes.

- [x] **Step 1: Write the failing tests** (helper `row(key, kind, tab:)` as Task 3's):
  - `foldedShowsTheFolderUnderTheRecentThree`: shown `[t1,t2,t3]`, all `[t1…t5]`, open false → keys `[t1,t2,t3,"All Tabs"]`, folder title `"5"`, its `pageHeading == "Recent Tabs"`.
  - `unfoldedListsTheRestUnderTheFolder`: same, open true → `[t1,t2,t3,"All Tabs",t4,t5]`.
  - `noMoreTabsNoFolder`: shown `[t1,t2]`, all `[t1,t2]` → `[t1,t2]`.
  - `foldIsPerWindowAndGoesWithTheField`: `setOpen(true, a)`; `isOpen(a)` true, `isOpen(b)` false; `setOpen(false, a)` → false.
  - `onlyTheFolderRowIsTaken`: `SOBCommandBar.folder == "sob:tabs"`; `folderRow(key: "All Tabs", count: 2).kind == .page("sob:tabs")`. (The takes-false path for "setup" is checked live, Step 7: Set up Yab still unfolds.)
- [x] **Step 2: Run to verify they fail** — `swift test --filter SOBCommandBarTests`; Expected: "cannot find 'SOBCommandBar' in scope".
- [x] **Step 3: Implement** the Produces list. Rows from tabs keyed by `tab.id` so a tab is "in shown" by `row.tab`.
- [x] **Step 4: Run to verify they pass** — Expected: 5 pass.
- [x] **Step 5: The hooks** in FieldPlaces.swift:
  - quietRows: `parts[.recent] = SOBCommandBar.recentTabs(parts[.recent] ?? [], all: recent, in: self) // SOB hook`
  - takeOwn: `case .page(let what) where SOBCommandBar.takes(what, in: self): return true // SOB hook`
  SOB.md Hooks row: `Sources/Fast/FieldPlaces.swift` | 2 | Command bar: the All Tabs folder, and taking its row.
- [x] **Step 6: Run** — `scripts/sob/hooks.sh && swift test --filter SOB && ./design-check --file Sources/Fast/SOB/SOBCommandBar.swift`; Expected: ledger agrees, all pass, clean.
- [x] **Step 7: Live check** (`./build.sh`, relaunch): ⌘T shows "All Tabs" under Recent Tabs with the count; Return on it lists the rest; ↓ to one, Return switches to it. ⌘T again: folded. "Set up Yab" still unfolds.
- [x] **Step 8: Commit** — `feat(sob): the All Tabs folder in the command bar`

### Task 3: Matching tabs lead the typed list

**Files:**
- Modify: `Sources/Fast/SOB/SOBCommandBar.swift`, `Tests/FastTests/SOB/SOBCommandBarTests.swift`
- Modify: `Sources/Fast/Browser.swift` in `guess()`: one line just before `// Exact feature names stay above history and web completions.` (about line 7882)

**Interfaces:**
- Consumes: Task 2's `folderRow`, `isOpen`; `Suggestion.Kind.open`, `.sum`, `Suggestion.id`.
- Produces: `static let leading = 3`; `static func tabsFirst(_ list: [Suggestion], lead: Int?, open: Bool) -> (list: [Suggestion], lead: Int?)`.

`guess()` returns early for an empty field and for the field's places, so the hook only sees typed words.

- [x] **Step 1: Write the failing tests.** Helper `row(_ key: String, _ kind: Suggestion.Kind) -> Suggestion` (url `https://<key>.example`); compare `.map(\.key)`.
  - `tabRowsLeadInTheirOrder`: `[search s, ask a, open t1, visited v, open t2]` → `[t1, t2, s, a, v]`.
  - `moreTabsFoldUnderThree`: `[search s, open t1, visited v, open t2, open t3, open t4]`, open false → `[t1, t2, t3, "1 More Tabs", s, v]`; open true → `[t1, t2, t3, "1 More Tabs", t4, s, v]`.
  - `aSumStaysFirst`: `[sum 4, search s, open t1]` → `[4, t1, s]`.
  - `returnsRowIsTheSameRow`: `[search s, ask a, open t1]`, lead 0 → `lead` indexes `s`; lead 2 → `t1`; nil → nil.
  - `returnsTabIsNeverFolded`: `[search s, open t1, open t2, open t3, open t4]`, lead 4 (t4), open false → `[t1, t2, t4, "1 More Tabs", s]`, lead indexes `t4`.
  - `noTabsNoChange`: `[search s, visited v]`, lead 0 → same, lead 0.
- [x] **Step 2: Run to verify they fail** — `swift test --filter SOBCommandBarTests`; Expected: "has no member 'tabsFirst'".
- [x] **Step 3: Implement `tabsFirst`**: leading tabs (the first three `.open` rows, Return's tab swapped in for the third if it is past it); after a leading `.sum` if any, else at 0; then the folder row when tabs are left, and those tabs if open; the rest in order; `lead` found again by id.
- [x] **Step 4: Run to verify they pass** — Expected: all pass.
- [x] **Step 5: The hook** in `guess()`: `(list, lead) = SOBCommandBar.tabsFirst(list, lead: lead, open: SOBCommandBar.isOpen(ObjectIdentifier(self))) // SOB hook`; SOB.md row `Sources/Fast/Browser.swift` | 1. Run `scripts/sob/hooks.sh && swift test --filter SOB`; Expected: ledger agrees, all pass.
- [x] **Step 6: Live check:** type a word your tabs match: they lead, then the search, Ask Claude, Task for Claude; "settings" puts Settings on top.
- [x] **Step 7: Commit** — `feat(sob): matching tabs lead the command bar`

### Task 4: → and ← unfold and fold

**Files:**
- Modify: `Sources/Fast/SOB/SOBCommandBar.swift`
- Modify: `Sources/Fast/Omnibox.swift`, the field editor's command switch, one line before `case #selector(NSResponder.moveLeft(_:)) where browser.emojiWords != nil:` (about line 2092)

**Interfaces:**
- Consumes: `browser.picked`, `browser.offers`, `browser.typed`; Task 2's `folder`, `isOpen`, `takes`.
- Produces: `@MainActor static func arrow(right: Bool, in browser: Browser) -> Bool`: → on the folder row while folded unfolds; ← on the folder row while open, or on an `.open` row under it with nothing typed, folds and picks the folder row. Otherwise false.

- [ ] **Step 1: Implement `arrow`** (it reads the live field; checked live).
- [ ] **Step 2: The hook**: `case #selector(NSResponder.moveRight(_:)) where SOBCommandBar.arrow(right: true, in: browser), #selector(NSResponder.moveLeft(_:)) where SOBCommandBar.arrow(right: false, in: browser): return true // SOB hook`; SOB.md row `Sources/Fast/Omnibox.swift` | 1.
- [ ] **Step 3: Run** — `scripts/sob/hooks.sh && swift test --filter SOB`; Expected: ledger agrees, all pass.
- [ ] **Step 4: Live check:** ↓ to All Tabs, → unfolds, ↓ into the tabs, ← folds back onto All Tabs; typing "git", ← and → move the caret.
- [ ] **Step 5: Commit** — `feat(sob): arrows fold and unfold the tabs`

### Task 5: ⌘K opens the bar

**Files:**
- Modify: `Sources/Fast/SOB/SOBCommandBar.swift` (add `menuItem`)
- Modify: `Sources/Fast/App.swift` File menu: one line after `.shortcut(.newTab)` (about line 98)
- Modify: `SOB.md` (Hooks row; Features: "Command bar" with the spec path), this plan (ticks)

**Interfaces:**
- Consumes: `Browser.pressNewTab()`.
- Produces: `@MainActor static func menuItem(_ browser: Browser) -> some View`: `Button("Command Bar") { browser.pressNewTab() }.keyboardShortcut("k", modifiers: .command)`.

How ⌘K reaches it (App.swift key monitor, 2026-12-27): with the field up, the field answers ⌘K first (`fieldKey`, actions). Elsewhere Yab's keymap reads ⌘K as the field-only `.fieldActions`, calls `pageFirst` (the page keeps ⌘K if it uses it), and `perform` returns false for field-only actions, so the key goes on to the menu.

- [ ] **Step 1: Implement `menuItem`** (checked live).
- [ ] **Step 2: The hook**: `SOBCommandBar.menuItem(selected) // SOB hook`.
- [ ] **Step 3: SOB.md** App.swift row → 2 hooks; Features line.
- [ ] **Step 4: Run** — `scripts/sob/hooks.sh && swift test --filter SOB && ./design-check --file Sources/Fast/SOB/SOBCommandBar.swift`; Expected: ledger agrees, all pass, clean.
- [ ] **Step 5: Live check:** example.com: ⌘K opens the bar; github.com: ⌘K opens GitHub's palette; bar open on a row: ⌘K shows actions; ⌘T still opens it; File shows "Command Bar ⌘K". If ⌘K never reaches the menu on a plain page, rule and move the hook into `commands(_:key:shifted:)`'s `switch key`, still one line.
- [ ] **Step 6: Commit** — `feat(sob): ⌘K opens the command bar`

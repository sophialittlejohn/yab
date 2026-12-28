# SOB Glass Look Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Glass's five backgrounds as a row in Yab's Look card, and a pill (lock, domain, Ask) over the page.

**Architecture:** `SOBGlass` supplies the five presets and `SOBGlassRow`, which one hook puts under Yab's preset row in the Look card (see the ledger ruling: not a page of Yab's presets). `SOBPill` is a SwiftUI view, overlaid on each page by one hook in App.swift's `half(_:)`; what it shows comes from a pure `SOBPill.Content`.

**Tech Stack:** Swift (Swift 6 toolchain, Swift 5 language mode), SwiftUI, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-27-sob-glass-look-design.md`

## Global Constraints

- SOB rules (SOB.md): code in `Sources/Fast/SOB/`, tests in `Tests/FastTests/SOB/`, names prefixed `SOB`; each hook is one line marked `// SOB hook`, listed in SOB.md's Hooks table; `scripts/sob/hooks.sh` must agree.
- Presets, main then links: Fog `CFD6E1` · `E7E9ED`, `E6DCCF`; Slate `64748B` · `94A3B8`, `CBD5E1`; Night `0F172A` · `1E293B`, `3B4256`; Sage `C7D6CC` · `E8EEE9`, `C9D8E4`; Sand `E9DCCB` · `F5EFE7`, `D9C7B3`. Page name "Glass".
- No default look is set; Sophia's own look is untouched.
- The pill uses Yab's design tokens and passes `./design-check --file` on every SOB Swift file.
- Work on `sob`; unsigned commits ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`; no push without Sophia's okay. Don't edit `.claude/settings.json`.

## Review Focus

1. **Pages with no site.** file://, about:, Yab's own pages, a blank tab: no pill. Pinned by `noSiteNoPill` (Task 2).
2. **Clicks on the page next to the pill.** Only the capsule takes clicks; the rest of the overlay passes them to the page. Checked live in Task 3, Step 5.
3. **A long domain.** The domain truncates in the middle at 240 pt wide, so the pill never spans the page. Pinned by the frame in Task 3; checked live.
4. **Two pages side by side.** Each half has Yab's address bar (`barShown` is true in split), so no pill. Checked live if a split is at hand; otherwise noted.
5. **The Look row's opening dot.** A look matching no preset opened the row on Colors 1; with Glass first it opens on Fog. Acceptable; pinned by `unknownLookOpensOnGlass` (Task 1) so the change is deliberate.

---

### Task 1: Glass presets in the Look card

**Files:**
- Create: `Sources/Fast/SOB/SOBGlass.swift`
- Modify: `Sources/Fast/LookHarmony.swift` (the line that opens `static let pages: [Page] = [`)
- Test: `Tests/FastTests/SOB/SOBGlassTests.swift`

**Interfaces:**
- Produces: `enum SOBGlass { static let page: LookPresets.Page }`.

- [x] **Step 1: Write the failing tests** (`@testable import Fast`, Swift Testing)

```swift
@Test func glassIsTheFirstPage() {
    #expect(SOBGlass.page.name == "Glass")
    #expect(LookPresets.pages.first?.name == "Glass")
    #expect(LookPresets.pages.first?.presets == [
        .init(main: "CFD6E1", links: ["E7E9ED", "E6DCCF"]),
        .init(main: "64748B", links: ["94A3B8", "CBD5E1"]),
        .init(main: "0F172A", links: ["1E293B", "3B4256"]),
        .init(main: "C7D6CC", links: ["E8EEE9", "C9D8E4"]),
        .init(main: "E9DCCB", links: ["F5EFE7", "D9C7B3"]),
    ])
}
@Test func graysStayLastWithWhiteFirst() {
    #expect(LookPresets.pages.last?.name == "Grays")
    #expect(LookPresets.all[LookPresets.plainAt].preset.main == "FFFFFF")
}
@Test func fogIsFoundFromItsColors() {
    #expect(LookPresets.index(of: NSColor(hex: "CFD6E1")!, colors: ["E7E9ED", "E6DCCF"]) == 0)
}
@Test func unknownLookOpensOnGlass() {
    #expect(LookPresets.all[LookPresets.index(of: NSColor(hex: "CBD5FF")!, colors: [])].name == "Glass 1")
}
```

- [x] **Step 2: Run to verify they fail**

Run: `cd ~/Code/yab && swift test --filter SOBGlassTests 2>&1 | grep -E "error:|✘|✔ Test run" | head`
Expected: build error "cannot find 'SOBGlass' in scope".

- [x] **Step 3: Implement `SOBGlass.page`, then the hook**

`SOBGlass.page = LookPresets.Page(name: "Glass", presets: [...])` with the Global Constraints values, a doc comment naming the source (sophia-browser `src/shared/background.ts`, Glass spec §5.1). Hook: change `static let pages: [Page] = [` to `static let pages: [Page] = [SOBGlass.page, // SOB hook`.

- [x] **Step 4: Run to verify they pass, and Yab's look tests still do**

Run: `cd ~/Code/yab && swift test --filter "SOB|Look" 2>&1 | grep -E "✘|Test run with"`
Expected: `✔ Test run with N tests … passed`, no ✘.

- [x] **Step 5: SOB.md and the ledger check**

Hooks row: `` | `Sources/Fast/LookHarmony.swift` | 1 | Glass look: the Glass presets first in the Look card (SOBGlass) | ``. Features line: `- **Glass look** (SOBGlass, SOBPill): Glass's backgrounds in the Look card; the pill over the page. Spec: docs/superpowers/specs/2026-12-27-sob-glass-look-design.md`.
Run: `scripts/sob/hooks.sh` — Expected: `hooks: 7 in 4 files, ledger agrees`. Run `./design-check --file` on both new files — Expected: no output.

- [x] **Step 6: Commit** — `feat(sob): Glass presets in the Look card` (SOBGlass.swift, SOBGlassTests.swift, LookHarmony.swift, SOB.md).

### Task 2: What the pill shows

**Files:**
- Create: `Sources/Fast/SOB/SOBPill.swift` (the `Content` value only, in this task)
- Test: `Tests/FastTests/SOB/SOBPillTests.swift`

**Interfaces:**
- Produces: `struct SOBPill: View` (body in Task 3) with nested `struct Content: Equatable { let secure: Bool; let host: String }` and `static func content(address: URL?, blank: Bool) -> Content?`. Content exists only for http and https with a host; `www.` is dropped from the front of the host; the port is not shown.

- [x] **Step 1: Write the failing tests**

```swift
@Test func httpsShowsALockAndTheHost() {
    #expect(SOBPill.content(address: URL(string: "https://www.github.com/pricing"), blank: false) == .init(secure: true, host: "github.com"))
}
@Test func httpShowsAnOpenLock() {
    #expect(SOBPill.content(address: URL(string: "http://example.com:8080/a"), blank: false) == .init(secure: false, host: "example.com"))
}
@Test func noSiteNoPill() {
    for address in ["file:///Users/x/a.pdf", "about:blank", "yab://settings", "https://"] {
        #expect(SOBPill.content(address: URL(string: address), blank: false) == nil)
    }
    #expect(SOBPill.content(address: nil, blank: false) == nil)
    #expect(SOBPill.content(address: URL(string: "https://github.com"), blank: true) == nil)
}
@Test func onlyALeadingWwwIsDropped() {
    #expect(SOBPill.content(address: URL(string: "https://wwwx.dev"), blank: false)?.host == "wwwx.dev")
    #expect(SOBPill.content(address: URL(string: "https://docs.www.dev"), blank: false)?.host == "docs.www.dev")
}
```

- [x] **Step 2: Run to verify they fail** — `swift test --filter SOBPillTests`; Expected: "cannot find 'SOBPill' in scope".

- [x] **Step 3: Implement** `SOBPill` with `Content` and `content(address:blank:)`; give it `let browser: Browser`, `let tab: Tab` and a placeholder `body` (`EmptyView()`), so Task 3 only writes the body.

- [x] **Step 4: Run to verify they pass** — `swift test --filter SOB`; Expected: all SOB tests pass.

- [x] **Step 5: Commit** — `feat(sob): what the pill shows` (SOBPill.swift, SOBPillTests.swift).

### Task 3: The pill on the page

**Files:**
- Modify: `Sources/Fast/SOB/SOBPill.swift` (the body)
- Modify: `Sources/Fast/App.swift` (`half(_:)`, around line 1303: one overlay line)
- Modify: `SOB.md` (the App.swift hook row)

**Interfaces:**
- Consumes: `SOBPill.content(address:blank:)` (Task 2); Yab's `tab.address`, `tab.isBlank`, `browser.barShown`, `browser.pressOpenAddress()` (Browser.swift:3952), `browser.toggleChat()` (ChatColumn.swift:315).

- [x] **Step 1: Write the body**

Nothing when `browser.barShown` or `content` is nil. Otherwise a capsule: lock symbol (`lock.fill` / `lock.open`), the host (one line, middle truncation, at most 240 pt wide), a hairline divider, an "Ask" button. Tapping the lock or host calls `browser.pressOpenAddress()`; Ask calls `browser.toggleChat()`. Glass from Yab's own plate/material helper as `design-check` accepts it (run it and follow its message); Yab's type sizes and spacing tokens. The overlay outside the capsule takes no hits (`.contentShape` on the capsule only).

- [x] **Step 2: Add the hook**

On the `VStack(spacing: 0)` in `half(_:)` that holds the bar and the page:
`.overlay(alignment: .topLeading) { SOBPill(browser: browser, tab: tab).padding(.top, 9).padding(.leading, SOBPill.leading) } // SOB hook`
(one line; `static let leading: CGFloat` on SOBPill, measured in Step 5). SOB.md Hooks row: `` | `Sources/Fast/App.swift` | 1 | Glass look: the pill over each page (SOBPill) | ``.

- [x] **Step 3: Checks** — `scripts/sob/hooks.sh` (Expected: `hooks: 8 in 5 files, ledger agrees`), `./design-check --file Sources/Fast/SOB/SOBPill.swift` (no output), `swift test --filter SOB` (all pass).

- [x] **Step 4: Build** — `./build.sh`; Expected: `built: build/SOB.app`.

- [x] **Step 5: Live check** (quit SOB, launch `build/SOB.app`, screenshots)
  - The pill sits at the page's top left, clear of the window's buttons when they show (hover the top-left corner); set `SOBPill.leading` from what you see, rebuild if it changed.
  - The pill names the site with a lock; clicking the host opens the field on the address; Ask opens the chat column.
  - A click on the page just right of the pill reaches the page.
  - In the Look card (Settings › Look, or the space's look), the first row is the five Glass dots; picking Fog paints the window Fog. Put Sophia's look back afterwards (`CBD5FF`, no links) unless she asks to keep Fog.
  - ⇧⌘D (address bar on): the pill goes; off again: it's back.

- [x] **Step 6: Commit** — `feat(sob): the pill over the page` (SOBPill.swift, App.swift, SOB.md, this plan's ticks).

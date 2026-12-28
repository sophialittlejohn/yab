# SOB command bar

Status: draft for Sophia's approval · 2026-12-27

## Why

Sophia Browser's command bar is how you get around: no tabs on screen, one
bar that opens on ⌘K or ⌘T, always shows your recent tabs, and finds a tab
as you type (Glass UI spec §5.3). SOB's tabless window (2026-12-26) already
made Yab's field the way in; this makes it the bar Sophia asked for.

**Designed for Yab's Full field** (Sophia's choice, 2026-12-27: she switched
Settings › Field style to Full and wants the bar built for it). The hooks sit
in the list Yab builds for every style, and change it only for Full: Arc's
and Compact's five-row card keep Yab's own list (see Full only below).

## Goals

- **⌘K and ⌘T both open the bar**, on your recent tabs (Yab's Full field).
- **Recent tabs always show:** empty, the bar lists them under "Recent Tabs"
  (Yab already does);
  typing, the open tabs that match lead the list, above search and history.
- **Site first for ⌘K:** on a site that uses ⌘K itself (GitHub, Slack,
  Linear), ⌘K is the site's; anywhere else it opens the bar. ⌘T always opens
  the bar.

## Non-goals

- The bar's look (Glass type and colors). A later project.
- A SOB panel of its own (rejected for the tabless window: SOB would own
  search, ranking and switching).
- Changing what ⌘K does inside the open bar: it still shows the chosen row's
  actions (Copy URL, Duplicate Tab…), as Raycast does.

## Anti-goals

- Taking ⌘K from a site that uses it.
- Search and history pushed out of sight: the Arc bar shows five rows, and
  typing must always leave room for them.

## What Yab already has (found 2026-12-27)

- **The Full field** (seen live 2026-12-27, Sophia's profile): ⌘T opens a
  panel over the page. Empty, it shows headed sections: "Recent Tabs" (three
  tabs, the one in front left out), "Frequent", "Quick Actions", "Set up
  Yab". Typed ("sob"), it shows about nine rows with no headings: the search
  for the words (Return's row, highlighted), "Ask Claude", "Task for Claude",
  then the matching open tab ("Switch to Tab", a `.open` row) fourth, then
  search suggestions and the rest. The foot reads "Open in New Tab ↩ · Open
  Top Result ⇧↩ · Actions ⌘K".
- **The Arc bar** (`FieldStyle.arc`) shows the same list in a smaller card,
  five rows at most (`Omnibox.compactRows`).
- **⌘T** is `Browser.pressNewTab()`, from File › New Tab (App.swift:97).
- **⌘K inside the bar** is the field's own key (`Keymap` `.fieldActions`,
  `fieldKey`, FieldPlaces.swift:1983), answered before the menus.
- **Keys go to the page first** (`pageFirst`, App.swift:2290): a key a page
  may want (Yab's example: ⌘K in Slack) goes to the page, and is Yab's only
  if the page leaves it unused. That is "site first", built.
- **The typed list is finished in one place** (Browser.swift, the end of the
  field's answer, around line 7880): Yab ranks, inserts a sum, merges search
  suggestions, lifts reading mode, lifts an exact command name to the top,
  then shows the list.

## Approaches

One sensible way: two hooks on Yab's field. A SOB panel was rejected for
the tabless window and the reasons hold. Sophia chose: tabs as their own
group on top while typing, site first for ⌘K, and the Full field.

## The design

One file, `Sources/Fast/SOB/SOBCommandBar.swift`, two hooks.

### ⌘K opens the bar

- **Hook** in App.swift's File menu, the line after New Tab: a menu item
  "Command Bar" that calls `selected.pressNewTab()`, with ⌘K as its key
  (`SOBCommandBar.menuItem(selected) // SOB hook`, a view in the SOB file).
- With the bar open, the field answers ⌘K first (actions), as now.
- On a page, the key goes through Yab's page-first path, so a site that uses
  ⌘K gets it. **The builder confirms** a menu key equivalent takes that path;
  if it doesn't, the hook goes where Yab hands an unused page key back, still
  one line.

### Tabs lead the typed list

- **`SOBCommandBar.tabsFirst(_ list: [Suggestion], lead: Int?) -> ([Suggestion], Int?)`**:
  - Moves the open-tab rows (`.open`) to the top, in Yab's own order, **three
    at most**; further tab rows stay where Yab ranked them.
  - A row Yab pins first, a sum's answer, stays first, with the tabs under it.
  - The search for the words, Ask Claude and Task for Claude come after the
    tabs.
  - `lead` (Return's row) follows its row by id: Return does what Yab chose.
    Yab chooses "Switch to Tab" when the typed words name an open tab's
    address.
  - Nothing to move, the list comes back as it was.
- **Hook** in Browser.swift, just before the exact-command lift, so a typed
  feature name ("settings") still goes to the very top:
  `(list, lead) = SOBCommandBar.tabsFirst(list, lead: lead) // SOB hook`
- **Tests** on plain `Suggestion` lists:
  - tab rows lead, in their order, others keep theirs
  - only three tabs lead; a fourth stays where it was
  - a sum stays first, tabs under it
  - Return's row is the same row after the move
  - no tab rows: the list unchanged

### The Tabs folder (Sophia, 2026-12-27, approved)

- **Empty bar:** under Recent Tabs' rows, a row **"All Tabs"** with the count
  of open tabs as its detail, in the Recent Tabs section. Return or → on it
  lists every open tab under it, newest first; Return or ← on it (or ← on a
  tab under it, nothing typed) folds them away again. ↑↓ walk them and Return
  switches, as with any "Switch to Tab" row; ⌘K on one shows its actions.
  Folded again each time the field goes.
- **Which tabs:** the ones Yab's Recent Tabs draws from (this window's tabs,
  the front one, benched ones and favorites' pages left out). Tabs Yab closes
  ("Close tabs you haven't opened in", Settings › Tabs) are simply gone from
  it: SOB keeps no tab list and closes nothing. *Builder's call:* not other
  spaces' or windows' tabs, which Yab's empty list doesn't gather; typing
  finds those, as now.
- **Typing:** after the three leading tabs, a folder row **"N More Tabs"**
  when more open tabs match; it unfolds the same way. Return's row is never
  folded away: if it is a tab past the third, it takes the third place.
- **Full only** (Arc's and Compact's card keep Yab's short list).
- **How:** rows of Yab's own kinds (`.open`, and `.page("sob:tabs")` for the
  folder, like Yab's "Set up Yab" row that unfolds in place). Three more
  one-line hooks: the empty list's Recent Tabs (FieldPlaces.swift
  `quietRows`), taking the folder row (FieldPlaces.swift `takeOwn`), and →/←
  in the field (Omnibox.swift, beside Yab's own arrow cases).

### SOB's default field becomes Full

The tabless window (SOBTabless) writes `field.compact` and `field.arc` = true
into a new profile, making Arc the default. It stops writing them, so a new
profile gets Yab's own default, Full. Profiles that already chose (Sophia's is
Full) are untouched either way. `sidebar` and `sidebar.shut` stay as they are.
The tabless spec and its tests change in the same commit.

### SOB.md

The two hook rows (App.swift, Browser.swift) and "Command bar" in Features;
the Tabless window line says Full, not Arc.

## Calls I made (check these)

- **Three tabs at most lead while typing**, the same three Full shows under
  "Recent Tabs" when empty, so the search, Ask Claude and Task stay in the top
  six of about nine rows.
- **No "Tabs" heading while typing.** Full's typed list has no headings, and
  each tab row already ends "Switch to Tab". A heading would mean a hook in
  Yab's row drawing, not its list.
- **Return does what Yab picks**, not always the top row: typing "goo" and
  Return searches Google even with a Google tab on top; "google.com" and
  Return switches to it. The highlight follows Return's row, so with tabs on
  top it can sit under them (fourth, say). ⇧↩ "Open Top Result" opens the top
  row, which is then the first tab.
- **SOB's default field becomes Full** for new profiles, to match yours.
- **The menu item is named "Command Bar"** in File, under New Tab.

## Left to the builder

- Whether a SwiftUI menu key equivalent goes to the page first (see above).
- Whether Settings › Shortcuts lists the new item, and whether anything else
  of Yab's is on ⌘K outside the field (none found: ⌥⌘K is the dev sheet,
  plain K is Mail's).

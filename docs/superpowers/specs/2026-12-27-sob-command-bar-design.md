# SOB command bar

Status: draft for Sophia's approval · 2026-12-27

## Why

Sophia Browser's command bar is how you get around: no tabs on screen, one
bar that opens on ⌘K or ⌘T, always shows your recent tabs, and finds a tab
as you type (Glass UI spec §5.3). SOB's tabless window (2026-12-26) already
made Yab's Arc bar the way in; this makes it the bar Sophia asked for.

## Goals

- **⌘K and ⌘T both open the bar**, on your recent tabs (Yab's Arc bar).
- **Recent tabs always show:** empty, the bar lists them (Yab already does);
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

- **The Arc bar** (`FieldStyle.arc`, SOB's default): empty ⌘T lists the tabs
  used last, the one in front left out, five at most, each ending "Switch to
  Tab". Typed, it shows Yab's ranked rows, five at most
  (`Omnibox.compactRows`); an open tab that matches is a `.open` row,
  "Switch to Tab".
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

One sensible way: two hooks on Yab's Arc bar. A SOB panel was rejected for
the tabless window and the reasons hold. Sophia chose: tabs as their own
group on top while typing, and site first for ⌘K.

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

### SOB.md

The two hook rows (App.swift, Browser.swift) and "Command bar" in Features.

## Calls I made (check these)

- **Three tabs at most lead while typing**, so search is at worst the fourth
  of five rows.
- **No "Tabs" heading.** The Arc bar has none, and each tab row already
  ends "Switch to Tab".
- **Return does what Yab picks**, not always the top row: typing "goo" and
  Return searches Google even with a Google tab on top; "google.com" and
  Return switches to it.
- **The menu item is named "Command Bar"** in File, under New Tab.

## Left to the builder

- Whether a SwiftUI menu key equivalent goes to the page first (see above).
- Whether Settings › Shortcuts lists the new item, and whether anything else
  of Yab's is on ⌘K outside the field (none found: ⌥⌘K is the dev sheet,
  plain K is Mail's).

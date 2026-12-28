# SOB tabless window

Status: approved by Sophia · 2026-12-26

## Why

Sophia Browser's Glass UI has no tab strip: one window, a command bar that
holds your open pages, and the page edge to edge. This is the first step of
painting that concept onto Yab, per the SOB fork rules (SOB.md): Yab stays the
base, and SOB adds through `Sources/Fast/SOB/` and one-line hooks.

## Goals

- SOB opens with no tabs on screen: no column, no strip.
- ⌘T (and ⌘L, ⌘K) is how you get to your open pages: empty, it lists the tabs
  you used last, each with "Switch to Tab"; typing searches tabs, history and
  the web as Yab already does.
- The sidebar stays as an escape hatch: ⌘S brings it back for pins, spaces and
  downloads, and it stays until you hide it.

## Non-goals

- The Glass look (gradient backgrounds, glass panels, Inter, the tokens). That
  is the next project.
- The dashboard, widgets and the agent panel. Later projects.
- A SOB command panel of its own. Rejected below.

## Anti-goals

- Any change to how Yab ranks, searches or switches tabs. Upstream keeps
  owning that, and SOB keeps getting its improvements.
- Overriding a choice Sophia makes in Settings. SOB sets defaults; a setting
  she changes stays changed (except the sidebar's starting state, below).

## What Yab already has (found 2026-12-26)

- **Field style "Arc"** (Settings › Search; `FieldStyle.arc`, stored as
  `field.compact` + `field.arc`, Prefs.swift:131-144). A wide command bar with
  taller rows. Empty ⌘T lists the tabs looked at last, the one in front left
  out, at most 5 (`Omnibox.compactRows`), each ending "Switch to Tab", with one
  row of Now on top when something can't wait (FieldPlaces.swift:817-841).
  This is upstream's docs/field-like-arc.md, since built.
- **The column put away** (`sidebar` + `sidebar.shut`, Prefs.swift:379-395).
  ⌘S toggles it; the page takes the whole window. The window's left edge
  brings the column out over the page for a moment, as it does in Yab.
- **The address bar** (⇧⌘D, `addressbar`), which stands over the page and
  names the site. Off by default.

## Approaches

1. **Reuse Yab's field (chosen by Sophia).** SOB sets Yab's own settings:
   field style Arc and the column put away (Arc later dropped for Yab's
   Full: command bar spec, 2026-12-27). One hook, no new UI. Search,
   ranking and tab switching stay Yab's.
2. **Own SOB panel.** A command panel built to the Glass mockup, replacing
   Yab's field. It looks right from day one, but SOB then owns search, ranking
   and tab switching, stops getting upstream's field improvements, and needs
   several riskier hooks. Rejected.

## The design

One file, `Sources/Fast/SOB/SOBTabless.swift`, and one hook.

- **Hook:** the first line of `Preferences.init()` (Prefs.swift:1071), before
  any setting is read:
  `SOBTabless.prepare(Store.settings) // SOB hook`
- **`SOBTabless.prepare(_ store: UserDefaults)`** does two things:
  - Writes defaults only where the key is absent, so they apply only where
    Sophia has never chosen: `sidebar` = true, `field.compact` = true,
    `field.arc` = true. (Not `register(defaults:)`: registered defaults are
    the whole process's and reached every other settings store, found
    2026-12-26 when they broke Yab's own FieldStyleTests.)
  - Sets `sidebar.shut` = true outright, so every launch starts with the
    column put away, even if she left it out last time. Within a session it
    stays wherever ⌘S puts it.
- **Tests** in `Tests/FastTests/SOB/SOBTablessTests.swift`, against a
  throwaway `UserDefaults` suite:
  - a fresh store gets Yab's own field style (Full since 2026-12-27; Arc
    before), sidebar on, column shut
  - a store where she chose Full or Compact keeps that choice
  - a store where she chose the strip (`sidebar` = false) keeps it
  - a store with `sidebar.shut` = false is shut again
- **SOB.md:** the Prefs.swift hook in the Hooks table, and "Tabless window" in
  the Features list.

## Calls I made (check these)

- **The pill waits for the Glass look project.** With nothing on screen, you
  can't see which site you're on. For now that's Yab's address bar, off by
  default and one ⇧⌘D away. The Glass pill (lock, domain, Ask) gets built in
  the Glass look project, where it fits the rest of the look.
- **Five tabs in the empty list** is Yab's number. Typing finds any tab.
- **The left-edge peek stays.** Moving the pointer to the window's left edge
  brings the column out over the page, which is Yab's behavior and costs
  nothing to keep.
- **Every launch starts hidden** is the one setting SOB forces.

## Left to the builder

- Settled in planning: `SyncCenter` builds a second `Preferences()` mid-session
  (SyncCenter.swift:1931), so `sidebar.shut` is forced only on the first
  `prepare` of a launch; and `prepare` does nothing under `Store.testing`, so
  Yab's own unit tests keep their settings.
- Checking that the build and `swift test --filter SOB` pass, and that the
  ledger check (`scripts/sob/hooks.sh`) agrees.

# SOB Glass look

Status: approved by Sophia · 2026-12-27

## Why

Sophia Browser's Glass UI puts the page on a soft three-color gradient and
names the site in a small pill instead of an address bar
(sophia-browser `docs/superpowers/specs/2026-12-04-glass-ui-design.md` §5.1-5.2).
With the tabless window (2026-12-26) SOB has no address on screen at all, so
the pill is also what tells you where you are.

## Goals

- Glass's five backgrounds, one click away in Yab's Look card: Fog, Slate,
  Night, Sage, Sand.
- A pill over the page's top left: a lock (or an open lock on plain http),
  the site's domain, and Ask, which opens Yab's chat beside the page.

## Non-goals

- Inter and Glass's colors on Yab's panels, menus and field (rejected below;
  the command bar project comes next and owns the bar's look).
- Changing Sophia's current look. She chose her own (a light blue,
  `CBD5FF`); SOB sets no default look.
- Find-in-page or swipe arrows in the pill (Glass §5.2 moves them there;
  Yab already has its own).

## Anti-goals

- Hooks inside Yab's frequently changed views beyond the one overlay line.
- A pill that hides what the page is doing: it must never take clicks
  meant for the page outside its own small shape.

## What Yab already has (found 2026-12-27)

- **Look presets** (`LookPresets.pages`, LookHarmony.swift:53-84): pages of
  dots in the Look card (`LookPresetRow`, SpaceLook.swift:518). A preset is a
  main color and up to two more (`Preset(main:links:)`), worn as a gradient
  from the top left to the bottom right: Glass's 135° three-stop gradient.
- **"A color" background** (`Backdrop.color`, Design.swift:85-102): the page
  laid 8 pt in from the window's edges with round corners, Glass's page
  inset. Sophia's SOB already uses it.
- **Frosted and Liquid Glass windows** (WindowGlass.swift), and grain.
- **Chat beside the page**: `Browser.toggleChat()` (ChatColumn.swift:315).

## Approaches

1. **Yab's Look and a pill (chosen by Sophia).** The Glass backgrounds become
   a row of presets in Yab's own Look card; the pill is a small SOB view
   over the page. Two hooks. Yab's panels keep Yab's type and colors.
2. **Full Glass skin.** Also Inter and Glass's ink and accent on Yab's
   field, menus and panels. Matches the mockups, but needs hooks deep in
   views Yab changes constantly and fights Yab's design check. Rejected.

## The design

Two files in `Sources/Fast/SOB/`, two hooks.

### The Glass presets

- **`SOBGlass.swift`**: `enum SOBGlass` with `static let presets`, the five
  named presets in this order (main, then links, from sophia-browser
  `src/shared/background.ts` and the Glass spec):
  - Fog `CFD6E1` · `E7E9ED`, `E6DCCF`
  - Slate `64748B` · `94A3B8`, `CBD5E1`
  - Night `0F172A` · `1E293B`, `3B4256`
  - Sage `C7D6CC` · `E8EEE9`, `C9D8E4`
  - Sand `E9DCCB` · `F5EFE7`, `D9C7B3`

  and `SOBGlassRow`, the five dots drawn as Yab's preset row draws its own.
- **Hook** in SpaceLook.swift, under `LookPresetRow` in the Look card:
  `SOBGlassRow { pickPreset($0) } // SOB hook`, so a Glass dot is picked
  exactly as a Yab preset is. (Not a page of `LookPresets.pages`: found
  2026-12-27 that Yab's row pages by nine and its LookCardTests count five
  pages of nine.)
- **Tests:** the five presets and names; Yab's preset pages untouched.

### The pill

- **`SOBPill.swift`**: a SwiftUI view, `SOBPill(browser: Browser, tab: Tab)`.
  - A capsule on Yab's own glass material, about 28 pt tall: a lock symbol
    (`lock.fill` on https, `lock.open` on http), the domain (`www.` dropped),
    a hairline divider, and **Ask**.
  - The domain opens the field on the address, as ⌘L does. Ask calls
    `browser.toggleChat()`, and shows only where Yab's chat would open (AI on,
    something to chat with).
  - Hidden while the column is out (in its place or peeking), as with the
    address bar: the column's plate says where you are (Sophia, 2026-12-27).
  - At 55% until the pointer is over it, then whole, so it stays out of the
    page's way (Sophia, 2026-12-27).
  - A page on this Mac's own server (localhost, *.localhost, *.test, the
    loopback) shows its whole address without the scheme, port, path and
    query, up to 480 pt (Sophia, 2026-12-27).
  - The lock is closed only on https the page could vouch for: an untrusted
    certificate or a site flagged unsafe gets the open lock.
  - Shown only when the tab has an address, isn't blank, and Yab's address
    bar isn't up (`!browser.barShown`), so the two never stack.
  - Built from Yab's design tokens (Radius, Palette, its type sizes), so
    `design-check` passes.
- **Hook** in App.swift's `half(_:)` (around line 1303), an overlay at the
  page's top leading corner:
  `.overlay(alignment: .topLeading) { SOBPill(browser: browser, tab: tab) } // SOB hook`
- **Placement:** 8 pt down from the page's top (design-check's scale has no 9). Across from the left, far
  enough to clear the window's buttons when they show over the page (Glass:
  82 pt from the window's left edge). The builder measures where Yab draws
  the buttons with the column put away.
- **Tests:** what the pill shows, as a value the view reads
  (`SOBPill.Content`, from an address): https gives a closed lock and the
  host without `www.`; http gives an open lock; a blank tab or no address
  gives none.

### SOB.md

The two hook rows (SpaceLook.swift, App.swift) and "Glass look" in the
Features list.

## Calls I made (check these)

- **The pill is always there** on a page, at the top left, where some sites
  put their logo. If it gets in the way, it can fade while you scroll; not in
  this step.
- **No default look.** You already chose yours; the Glass row is where you
  pick Fog or another.
- **Clicking the domain opens the field on the address** (⌘L), since there's
  no address bar to click.
- **Dark mode** is Yab's: in a dark window Yab deepens each color the way it
  does for its own presets. Night is the dark preset.

## Left to the builder

- Where exactly the window's buttons sit over the page with the column put
  away, and the pill's left inset to clear them.
- Whether the overlay in `half(_:)` draws over the web view (the page is an
  AppKit view inside SwiftUI); if not, the nearest container that does,
  still one hook line.

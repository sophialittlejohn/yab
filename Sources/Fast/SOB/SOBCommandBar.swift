import Foundation
import Observation
import SwiftUI

/// SOB's command bar (docs/superpowers/specs/2026-12-27-sob-command-bar-design.md):
/// Yab's Full field, with an All Tabs folder under Recent Tabs that unfolds
/// every open tab. Rows are Yab's own kinds; the tabs are Yab's, and Yab
/// alone closes them.
enum SOBCommandBar {
    /// The folder row's `.page` kind, taken by `takes` (FieldPlaces' takeOwn).
    static let folder = "sob:tabs"

    /// The folder: its name, and how many tabs it holds, in Recent Tabs.
    /// Whether it is open is in the row itself, so the list draws it again
    /// when it flips: Yab redraws only rows whose data changed. It rides in
    /// `settingAnchor`, which Yab reads only for a `.setting` row.
    /// `counted`: the count beside the name; typing's "2 More Tabs" says it
    /// already.
    static func folderRow(key: String, count: Int, open: Bool, counted: Bool = true) -> Suggestion {
        var row = Suggestion(key: key, title: counted ? "\(count)" : "", url: nil, kind: .page(folder))
        row.pageHeading = "Recent Tabs"
        row.settingAnchor = open ? openMark : nil
        return row
    }

    fileprivate static let openMark = "sob:open"

    /// The empty bar's Recent Tabs: the rows Yab shows, then the folder when
    /// there are tabs past them, then those tabs if it is open.
    static func folded(shown: [Suggestion], all: [Suggestion], open: Bool) -> [Suggestion] {
        let seen = Set(shown.compactMap(\.tab))
        let rest = all.filter { row in row.tab.map { !seen.contains($0) } ?? true }
        guard !rest.isEmpty else { return shown }
        return shown + [folderRow(key: "All Tabs", count: all.count, open: open)] + (open ? rest : [])
    }

    // MARK: Typing

    /// How many open tabs lead what you type.
    static let leading = 3

    /// The hook in `guess()`: the open tabs the words name lead the list,
    /// three at most, after a sum's answer or a page Yab lifted to the top
    /// as Return's row, if there is one; the rest go in a
    /// folder under them, shown if it is open. Return's row is never folded
    /// away: a tab past the third that is Return's takes the third place.
    /// `lead` follows its row. `more`: open tabs the words also name that
    /// Yab left out (it offers three of this space's), after Yab's own.
    /// `named`: the tab rows the words name, which lead; Return's tab
    /// always does. Others stay where Yab put them.
    static func tabsFirst(_ list: [Suggestion], lead: Int?, open: Bool, more: [Suggestion] = [],
                          named: (Suggestion) -> Bool = { _ in true }) -> (list: [Suggestion], lead: Int?) {
        let listed = Set(list.compactMap(\.tab))
        let list = list + more.filter { row in row.tab.map { !listed.contains($0) } ?? false }
        let tabs = list.indices.filter { list[$0].kind == .open && ($0 == lead || named(list[$0])) }
        guard !tabs.isEmpty else { return (list, lead) }
        let leadID = lead.flatMap { list.indices.contains($0) ? list[$0].id : nil }
        var first = Array(tabs.prefix(leading))
        if let lead, tabs.contains(lead), !first.contains(lead), first.count == leading {
            first[leading - 1] = lead
            first.sort()
        }
        let rest = tabs.filter { !first.contains($0) }
        var others = list.indices.filter { !tabs.contains($0) }.map { list[$0] }
        var built: [Suggestion] = []
        // A sum's answer, or a page Yab lifted to the top as Return's row
        // (x.com for "x"), keeps the top; the words' own rows don't.
        let lifted = lead == 0 && !tabs.contains(0) && list.first.map { $0.kind != .open && !$0.isUnderWords } == true
        if others.first?.kind == .sum || lifted { built.append(others.removeFirst()) }
        built += first.map { list[$0] }
        if !rest.isEmpty {
            built.append(folderRow(key: "\(rest.count) More Tabs", count: rest.count, open: open, counted: false))
            if open { built += rest.map { list[$0] } }
        }
        built += others
        return (built, leadID.flatMap { id in built.firstIndex { $0.id == id } })
    }

    /// The hook in `guess()`: the window's fold, and the open tabs the
    /// words name past Yab's three. Named: the words begin words of the
    /// tab's name or its site (SavedPageMatch), not letters anywhere in its
    /// address, which Yab's own rows also take (Browser.openPageMatches).
    @MainActor static func typed(_ list: [Suggestion], lead: Int?, in browser: Browser) -> (list: [Suggestion], lead: Int?) {
        let needle = browser.typed.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty, changes(browser.prefs.fieldStyle) else { return (list, lead) }
        let tabs = Dictionary(browser.tabs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        func names(_ tab: Tab, _ url: URL) -> Bool { SavedPageMatch.matches(needle, title: tab.label + " " + tab.title, url: url) }
        let more = browser.tabs
            .filter { $0.id != browser.activeID && !$0.isBlank && !$0.bench && $0.shy == browser.privateBrowsing
                && !Agents.shared.sealed($0) }
            .sorted { $0.touched > $1.touched }
            .compactMap { tab -> Suggestion? in
                guard let url = tab.address, names(tab, url) else { return nil }
                return Suggestion(key: tab.label, title: Tab.place(url), url: url, kind: .open, tab: tab.id)
            }
        return tabsFirst(list, lead: lead, open: isOpen(ObjectIdentifier(browser), typing: true), more: more) { row in
            // Another window's or space's tab: its row's own name and address.
            let tab = row.tab.flatMap { tabs[$0] }
            return SavedPageMatch.matches(needle, title: tab.map { $0.label + " " + $0.title } ?? row.key, url: row.url)
        }
    }

    // MARK: Arrows

    /// Which folder row → or ← flips, or nil to leave the key to the field:
    /// → on the folded folder; ← on the open folder, or on a tab under it
    /// with nothing typed (the caret has nowhere to go).
    static func arrowFold(right: Bool, rows: [Suggestion], picked: Int?, typed: String) -> Int? {
        guard let picked, rows.indices.contains(picked) else { return nil }
        let row = rows[picked]
        if row.kind == .page(folder) { return row.isOpenFolder != right ? picked : nil }
        guard !right, typed.isEmpty, row.kind == .open,
              let above = rows[..<picked].lastIndex(where: { $0.kind == .page(folder) }),
              rows[above].isOpenFolder,
              rows[above + 1 ... picked].allSatisfy({ $0.kind == .open }) else { return nil }
        return above
    }

    /// The hook in the field's arrow keys (Omnibox): flips the folder,
    /// choosing it, or leaves the key to the field.
    @MainActor static func arrow(right: Bool, in browser: Browser) -> Bool {
        guard let at = arrowFold(right: right, rows: browser.offers, picked: browser.picked, typed: browser.typed) else { return false }
        browser.picked = at
        toggle(in: browser)
        return true
    }

    // MARK: ⌘K

    /// File › Command Bar, ⌘K, under New Tab: the same press as ⌘T. A page
    /// that uses ⌘K has it first (Yab's pageFirst), and the open field's
    /// own ⌘K, its actions, answers before the menus.
    @MainActor static func menuItem(_ browser: Browser) -> some View {
        Button("Command Bar") { browser.pressNewTab() }
            .keyboardShortcut("k", modifiers: .command)
    }

    // MARK: The fold, per window

    /// Windows whose folder is open, and whether it was opened over typed
    /// words: the empty list's All Tabs and typing's More Tabs fold apart,
    /// so one unfolded never opens the other over the search rows. Folded
    /// again when their field goes.
    @MainActor private static var open = [ObjectIdentifier: Bool]()

    @MainActor static func isOpen(_ id: ObjectIdentifier, typing: Bool = false) -> Bool { open[id] == typing }

    @MainActor static func setOpen(_ isOpen: Bool, _ id: ObjectIdentifier, typing: Bool = false) {
        open[id] = isOpen ? typing : nil
    }

    /// Arc's and Compact's five-row card keep Yab's own list: the spec's
    /// "Full only".
    static func changes(_ style: FieldStyle) -> Bool { style == .full }

    @MainActor private static func typing(_ browser: Browser) -> Bool {
        !browser.typed.trimmingCharacters(in: .whitespaces).isEmpty
    }

    // MARK: Yab's side

    /// The hook in `quietRows()`, once Yab has shared out its eight rows:
    /// the folder under Recent Tabs, from this window's tabs (Yab's
    /// `recent`: not the front tab, benched ones or favorites' pages).
    @MainActor static func recentTabs(_ parts: inout [FieldSection: [Suggestion]], all: [Tab], left: Int, in browser: Browser) {
        let rows = all.compactMap { tab in tab.address.map { Suggestion(key: tab.label, title: Tab.place($0), url: $0, kind: .open, tab: tab.id) } }
        guard changes(browser.prefs.fieldStyle) else { return }
        makeRoom(&parts, all: rows, left: left, open: isOpen(ObjectIdentifier(browser)))
    }

    /// Yab's empty list keeps to eight rows, and `left` is what Yab gave
    /// Recent Tabs, Quick Actions and Frequent. Folded, the folder takes one
    /// of them, from Frequent's last row, else Quick Actions'; the recent
    /// tabs Yab shows stay (FieldFavoritesTests), so with no row to give, no
    /// folder. Open, the tabs go past the
    /// eight, as an open favorites folder does. No recent tab shown (the
    /// section is off, or has no room): no folder.
    static func makeRoom(_ parts: inout [FieldSection: [Suggestion]], all: [Suggestion], left: Int, open: Bool) {
        guard let shown = parts[.recent], !shown.isEmpty else { return }
        let recent = shown
        if !open {
            let used = [FieldSection.recent, .actions, .frequent].reduce(0) { $0 + (parts[$1]?.count ?? 0) }
            let rest = all.contains { row in !recent.contains { $0.tab == row.tab } }
            guard rest else { return }
            if used + 1 > left {
                if let frequent = parts[.frequent], !frequent.isEmpty { parts[.frequent] = Array(frequent.dropLast()) }
                else if let actions = parts[.actions], !actions.isEmpty { parts[.actions] = Array(actions.dropLast()) }
                else { return }
            }
        }
        parts[.recent] = folded(shown: recent, all: all, open: open)
    }

    /// The hook in `takeOwn`: the folder row taken, Return on it, folds or
    /// unfolds it. Any other row is Yab's.
    @MainActor static func takes(_ what: String, in browser: Browser) -> Bool {
        guard what == folder else { return false }
        toggle(in: browser)
        return true
    }

    @MainActor static func toggle(in browser: Browser) {
        let id = ObjectIdentifier(browser)
        let typed = typing(browser)
        let opening = !isOpen(id, typing: typed)
        setOpen(opening, id, typing: typed)
        if opening { foldWhenTheFieldGoes(browser) }
        browser.guessAgain()
    }

    /// Once: the next change to whether the field is up folds it again.
    @MainActor private static func foldWhenTheFieldGoes(_ browser: Browser) {
        let id = ObjectIdentifier(browser)
        withObservationTracking { _ = browser.editing } onChange: {
            Task { @MainActor in setOpen(false, id) }
        }
    }
}

extension Suggestion {
    /// The command bar's folder row, open (SOBCommandBar.folderRow).
    var isOpenFolder: Bool { kind == .page(SOBCommandBar.folder) && settingAnchor == SOBCommandBar.openMark }
}

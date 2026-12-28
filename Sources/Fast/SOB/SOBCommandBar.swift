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
    /// three at most, after a sum's answer if there is one; the rest go in a
    /// folder under them, shown if it is open. Return's row is never folded
    /// away: a tab past the third that is Return's takes the third place.
    /// `lead` follows its row. `more`: open tabs the words also name that
    /// Yab left out (it offers three of this space's), after Yab's own.
    static func tabsFirst(_ list: [Suggestion], lead: Int?, open: Bool, more: [Suggestion] = []) -> (list: [Suggestion], lead: Int?) {
        let listed = Set(list.compactMap(\.tab))
        let list = list + more.filter { row in row.tab.map { !listed.contains($0) } ?? false }
        let tabs = list.indices.filter { list[$0].kind == .open }
        guard !tabs.isEmpty else { return (list, lead) }
        let leadID = lead.flatMap { list.indices.contains($0) ? list[$0].id : nil }
        var first = Array(tabs.prefix(leading))
        if let lead, tabs.contains(lead), !first.contains(lead), first.count == leading {
            first[leading - 1] = lead
            first.sort()
        }
        let rest = tabs.filter { !first.contains($0) }
        var others = list.indices.filter { list[$0].kind != .open }.map { list[$0] }
        var built: [Suggestion] = []
        if others.first?.kind == .sum { built.append(others.removeFirst()) }
        built += first.map { list[$0] }
        if !rest.isEmpty {
            built.append(folderRow(key: "\(rest.count) More Tabs", count: rest.count, open: open, counted: false))
            if open { built += rest.map { list[$0] } }
        }
        built += others
        return (built, leadID.flatMap { id in built.firstIndex { $0.id == id } })
    }

    /// The hook in `guess()`: the window's fold, and the open tabs the
    /// words name past Yab's three, matched as Yab matches them
    /// (Browser.openPageMatches: the page's name or its address).
    @MainActor static func typed(_ list: [Suggestion], lead: Int?, in browser: Browser) -> (list: [Suggestion], lead: Int?) {
        let needle = browser.typed.trimmingCharacters(in: .whitespaces).lowercased()
        let more = needle.isEmpty ? [] : browser.tabs
            .filter { $0.id != browser.activeID && !$0.isBlank && !$0.bench && $0.shy == browser.privateBrowsing
                && !Agents.shared.sealed($0) }
            .sorted { $0.touched > $1.touched }
            .compactMap { tab -> Suggestion? in
                guard let url = tab.address,
                      SavedPageMatch.matches(needle, title: tab.label + " " + tab.title, url: url)
                        || Address.pretty(url).contains(needle) else { return nil }
                return Suggestion(key: tab.label, title: Tab.place(url), url: url, kind: .open, tab: tab.id)
            }
        return tabsFirst(list, lead: lead, open: isOpen(ObjectIdentifier(browser)), more: more)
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

    /// Windows whose folder is open; folded again when their field goes.
    @MainActor private static var open = Set<ObjectIdentifier>()

    @MainActor static func isOpen(_ id: ObjectIdentifier) -> Bool { open.contains(id) }

    @MainActor static func setOpen(_ isOpen: Bool, _ id: ObjectIdentifier) {
        if isOpen { open.insert(id) } else { open.remove(id) }
    }

    // MARK: Yab's side

    /// The hook in `quietRows`: Recent Tabs' rows as Yab chose them, and the
    /// folder over all the tabs Recent Tabs draws from.
    @MainActor static func recentTabs(_ shown: [Suggestion], all: [Tab], in browser: Browser) -> [Suggestion] {
        let rows = all.compactMap { tab in
            tab.address.map { Suggestion(key: tab.label, title: Tab.place($0), url: $0, kind: .open, tab: tab.id) }
        }
        return folded(shown: shown, all: rows, open: isOpen(ObjectIdentifier(browser)))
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
        let opening = !isOpen(id)
        setOpen(opening, id)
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

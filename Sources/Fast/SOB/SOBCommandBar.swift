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
    static func folderRow(key: String, count: Int, open: Bool) -> Suggestion {
        var row = Suggestion(key: key, title: "\(count)", url: nil, kind: .page(folder))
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

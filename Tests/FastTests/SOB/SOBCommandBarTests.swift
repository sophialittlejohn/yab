import Foundation
import Testing
@testable import Fast

/// SOB's command bar (docs/superpowers/specs/2026-12-27-sob-command-bar-design.md):
/// the All Tabs folder, and open tabs leading what you type.
struct SOBCommandBarTests {
    private let ids: [String: UUID] = Dictionary(uniqueKeysWithValues: ["t1", "t2", "t3", "t4", "t5"].map { ($0, UUID()) })

    private func row(_ key: String, _ kind: Suggestion.Kind) -> Suggestion {
        Suggestion(key: key, title: key, url: URL(string: "https://\(key).example"), kind: kind,
                   tab: kind == .open ? ids[key] : nil)
    }

    private func tabs(_ keys: String...) -> [Suggestion] { keys.map { row($0, .open) } }

    @Test func foldedShowsTheFolderUnderTheRecentThree() {
        let rows = SOBCommandBar.folded(shown: tabs("t1", "t2", "t3"), all: tabs("t1", "t2", "t3", "t4", "t5"), open: false)
        #expect(rows.map(\.key) == ["t1", "t2", "t3", "All Tabs"])
        #expect(rows.last?.title == "5")
        #expect(rows.last?.pageHeading == "Recent Tabs")
    }

    @Test func unfoldedListsTheRestUnderTheFolder() {
        let rows = SOBCommandBar.folded(shown: tabs("t1", "t2", "t3"), all: tabs("t1", "t2", "t3", "t4", "t5"), open: true)
        #expect(rows.map(\.key) == ["t1", "t2", "t3", "All Tabs", "t4", "t5"])
    }

    /// The row says whether it is open, so the list draws it again when it
    /// flips (Yab redraws only rows whose data changed).
    @Test func theFolderRowCarriesItsState() {
        #expect(!SOBCommandBar.folderRow(key: "All Tabs", count: 2, open: false).isOpenFolder)
        #expect(SOBCommandBar.folderRow(key: "All Tabs", count: 2, open: true).isOpenFolder)
        #expect(SOBCommandBar.folderRow(key: "All Tabs", count: 2, open: true) != SOBCommandBar.folderRow(key: "All Tabs", count: 2, open: false))
    }

    @Test func noMoreTabsNoFolder() {
        #expect(SOBCommandBar.folded(shown: tabs("t1", "t2"), all: tabs("t1", "t2"), open: false).map(\.key) == ["t1", "t2"])
    }

    @MainActor @Test func foldIsPerWindowAndGoesWithTheField() {
        final class Window {}
        let a = Window(), b = Window()
        SOBCommandBar.setOpen(true, ObjectIdentifier(a))
        #expect(SOBCommandBar.isOpen(ObjectIdentifier(a)))
        #expect(!SOBCommandBar.isOpen(ObjectIdentifier(b)))
        SOBCommandBar.setOpen(false, ObjectIdentifier(a))
        #expect(!SOBCommandBar.isOpen(ObjectIdentifier(a)))
    }

    @Test func onlyTheFolderRowIsTaken() {
        #expect(SOBCommandBar.folder == "sob:tabs")
        #expect(SOBCommandBar.folderRow(key: "All Tabs", count: 2, open: false).kind == .page("sob:tabs"))
    }

    // MARK: Typing

    private func keys(_ result: (list: [Suggestion], lead: Int?)) -> [String] { result.list.map(\.key) }

    @Test func tabRowsLeadInTheirOrder() {
        let list = [row("s", .search), row("a", .ask), row("t1", .open), row("v", .visited), row("t2", .open)]
        #expect(keys(SOBCommandBar.tabsFirst(list, lead: 0, open: false)) == ["t1", "t2", "s", "a", "v"])
    }

    @Test func moreTabsFoldUnderThree() {
        let list = [row("s", .search), row("t1", .open), row("v", .visited), row("t2", .open), row("t3", .open), row("t4", .open)]
        #expect(keys(SOBCommandBar.tabsFirst(list, lead: 0, open: false)) == ["t1", "t2", "t3", "1 More Tabs", "s", "v"])
        #expect(keys(SOBCommandBar.tabsFirst(list, lead: 0, open: true)) == ["t1", "t2", "t3", "1 More Tabs", "t4", "s", "v"])
    }

    @Test func aSumStaysFirst() {
        let list = [row("4", .sum), row("s", .search), row("t1", .open)]
        #expect(keys(SOBCommandBar.tabsFirst(list, lead: 0, open: false)) == ["4", "t1", "s"])
    }

    @Test func returnsRowIsTheSameRow() {
        let list = [row("s", .search), row("a", .ask), row("t1", .open)]
        let fromSearch = SOBCommandBar.tabsFirst(list, lead: 0, open: false)
        #expect(fromSearch.lead.map { fromSearch.list[$0].key } == "s")
        let fromTab = SOBCommandBar.tabsFirst(list, lead: 2, open: false)
        #expect(fromTab.lead.map { fromTab.list[$0].key } == "t1")
        #expect(SOBCommandBar.tabsFirst(list, lead: nil, open: false).lead == nil)
    }

    @Test func returnsTabIsNeverFolded() {
        let list = [row("s", .search), row("t1", .open), row("t2", .open), row("t3", .open), row("t4", .open)]
        let result = SOBCommandBar.tabsFirst(list, lead: 4, open: false)
        #expect(keys(result) == ["t1", "t2", "t4", "1 More Tabs", "s"])
        #expect(result.lead.map { result.list[$0].key } == "t4")
    }

    @Test func noTabsNoChange() {
        let list = [row("s", .search), row("v", .visited)]
        let result = SOBCommandBar.tabsFirst(list, lead: 0, open: false)
        #expect(keys(result) == ["s", "v"])
        #expect(result.lead == 0)
    }

    /// Yab offers three of this space's tabs for what you type; the others
    /// that match, which SOB finds, go in the folder after Yab's own.
    @Test func moreFoundTabsGoInTheFolder() {
        let list = [row("s", .search), row("t1", .open)]
        let result = SOBCommandBar.tabsFirst(list, lead: 0, open: true, more: tabs("t1", "t2"))
        #expect(keys(result) == ["t1", "t2", "s"])
        let many = SOBCommandBar.tabsFirst([row("s", .search), row("t1", .open), row("t2", .open), row("t3", .open)],
                                           lead: 0, open: false, more: tabs("t4", "t5"))
        #expect(keys(many) == ["t1", "t2", "t3", "2 More Tabs", "s"])
    }

    // MARK: Arrows

    private func folderList(open: Bool) -> [Suggestion] {
        [row("t1", .open), SOBCommandBar.folderRow(key: "All Tabs", count: 3, open: open)] + (open ? tabs("t2", "t3") : [])
    }

    /// → on the folded folder unfolds it; ← on the open folder, or on a tab
    /// under it with nothing typed, folds it with the folder chosen.
    @Test func arrowsFoldAndUnfold() {
        #expect(SOBCommandBar.arrowFold(right: true, rows: folderList(open: false), picked: 1, typed: "") == 1)
        #expect(SOBCommandBar.arrowFold(right: false, rows: folderList(open: true), picked: 1, typed: "") == 1)
        #expect(SOBCommandBar.arrowFold(right: false, rows: folderList(open: true), picked: 3, typed: "") == 1)
    }

    /// Anywhere else the arrows are the field's: the caret moves.
    @Test func arrowsElsewhereAreTheField() {
        #expect(SOBCommandBar.arrowFold(right: true, rows: folderList(open: true), picked: 1, typed: "") == nil)
        #expect(SOBCommandBar.arrowFold(right: false, rows: folderList(open: false), picked: 1, typed: "") == nil)
        #expect(SOBCommandBar.arrowFold(right: false, rows: folderList(open: true), picked: 3, typed: "git") == nil)
        #expect(SOBCommandBar.arrowFold(right: false, rows: folderList(open: true), picked: 0, typed: "") == nil)
        #expect(SOBCommandBar.arrowFold(right: true, rows: folderList(open: false), picked: nil, typed: "") == nil)
    }

    // MARK: Eight rows

    /// Yab's empty list keeps to eight rows (FieldFavoritesTests): folded,
    /// the folder takes one of them, from Frequent, then Quick Actions; only
    /// when the eight are full. Yab's recent tabs are never given up: with
    /// nothing else to give, no folder.
    @Test func theFolderTakesOneOfTheEight() {
        let all = tabs("t1", "t2", "t3", "t4", "t5")
        var parts: [FieldSection: [Suggestion]] = [.recent: tabs("t1", "t2", "t3"),
                                                   .actions: [row("a1", .quickAction("a1"))],
                                                   .frequent: [row("v1", .visited), row("v2", .visited)]]
        SOBCommandBar.makeRoom(&parts, all: all, left: 6, open: false)
        #expect(parts[.recent]?.map(\.key) == ["t1", "t2", "t3", "All Tabs"])
        #expect(parts[.frequent]?.map(\.key) == ["v1"])
        #expect(parts[.actions]?.map(\.key) == ["a1"])

        var roomy = parts
        roomy[.recent] = tabs("t1", "t2", "t3"); roomy[.frequent] = [row("v1", .visited)]
        SOBCommandBar.makeRoom(&roomy, all: all, left: 8, open: false)
        #expect(roomy[.frequent]?.map(\.key) == ["v1"])

        var tight: [FieldSection: [Suggestion]] = [.recent: tabs("t1", "t2", "t3"), .actions: [row("a1", .quickAction("a1"))]]
        SOBCommandBar.makeRoom(&tight, all: all, left: 4, open: false)
        #expect(tight[.actions]?.isEmpty == true)
        var tightest: [FieldSection: [Suggestion]] = [.recent: tabs("t1", "t2", "t3")]
        SOBCommandBar.makeRoom(&tightest, all: all, left: 3, open: false)
        #expect(tightest[.recent]?.map(\.key) == ["t1", "t2", "t3"])
    }

    /// Open, the tabs go past the eight, as favorites do; nothing else shrinks.
    @Test func openTheTabsGoPastTheEight() {
        var parts: [FieldSection: [Suggestion]] = [.recent: tabs("t1", "t2", "t3"), .frequent: [row("v1", .visited)]]
        SOBCommandBar.makeRoom(&parts, all: tabs("t1", "t2", "t3", "t4"), left: 4, open: true)
        #expect(parts[.recent]?.map(\.key) == ["t1", "t2", "t3", "All Tabs", "t4"])
        #expect(parts[.frequent]?.map(\.key) == ["v1"])
    }

    /// A page Yab lifts to the top as Return's row, as x.com for "x"
    /// (FieldRankTests), stays first, as a sum does; the words' own rows
    /// (search, Ask) go under the tabs.
    @Test func aPageYabLiftsStaysFirst() {
        let list = [row("x.com", .visited), row("s", .search), row("t1", .open)]
        let result = SOBCommandBar.tabsFirst(list, lead: 0, open: false)
        #expect(keys(result) == ["x.com", "t1", "s"])
        #expect(result.lead == 0)
        let notReturns = SOBCommandBar.tabsFirst(list, lead: 1, open: false)
        #expect(keys(notReturns) == ["t1", "x.com", "s"])
    }

    /// Only the tabs the words name lead (FieldRankTests: "q" is no lead for
    /// frequency.example); the others stay where Yab put them.
    @Test func onlyNamedTabsLead() {
        let list = [row("s", .search), row("t1", .open), row("t2", .open)]
        let result = SOBCommandBar.tabsFirst(list, lead: 0, open: false, named: { $0.key == "t2" })
        #expect(keys(result) == ["t2", "s", "t1"])
        #expect(result.lead.map { result.list[$0].key } == "s")
    }

    /// The empty list's fold and typing's are apart: All Tabs unfolded
    /// doesn't open typing's More Tabs over the search rows, nor back.
    @MainActor @Test func theEmptyListAndTypingFoldApart() {
        let id = ObjectIdentifier(NSObject())
        SOBCommandBar.setOpen(true, id, typing: false)
        #expect(SOBCommandBar.isOpen(id, typing: false))
        #expect(!SOBCommandBar.isOpen(id, typing: true))
        SOBCommandBar.setOpen(true, id, typing: true)
        #expect(SOBCommandBar.isOpen(id, typing: true))
        #expect(!SOBCommandBar.isOpen(id, typing: false))
        SOBCommandBar.setOpen(false, id)
        #expect(!SOBCommandBar.isOpen(id, typing: true))
    }

    /// Arc's and Compact's five-row card keep Yab's own list (the spec's
    /// "Full only"): no folder, no tabs over the search rows.
    @Test func onlyTheFullFieldIsChanged() {
        #expect(SOBCommandBar.changes(.full))
        #expect(!SOBCommandBar.changes(.compact))
        #expect(!SOBCommandBar.changes(.arc))
    }
}

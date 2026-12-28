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
}

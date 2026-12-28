import Foundation
import YabStore

/// SOB's tabless window (docs/superpowers/specs/2026-12-26-sob-tabless-window-design.md):
/// Yab's own settings, nothing of Yab's changed. Where Sophia never chose,
/// the tabs are in a column and the field is Yab's own (Full); at each
/// launch the column is put away, and ⌘S brings it back.
enum SOBTabless {
    /// The first `prepare` of this launch has run. Settings are read again
    /// mid-session (a sync lands, SyncCenter), and then the column stays
    /// where ⌘S left it.
    private static var prepared = false

    /// The hook's entry, from the top of `Preferences.init()`. Not in tests:
    /// Yab's own share one settings suite, and SOB must not change it.
    static func prepare(_ store: UserDefaults) {
        if Store.testing { return }
        apply(to: store, firstThisLaunch: !prepared)
        prepared = true
    }

    static func apply(to store: UserDefaults, firstThisLaunch: Bool) {
        // Yab's own keys (Prefs.swift: sidebar, sidebar.shut). The field
        // style is left to Yab's default, Full (command bar spec, 2026-12-27).
        // Written where absent, not registered: registered defaults are the
        // whole process's, and reached every other store Yab opens.
        for key in ["sidebar"] where store.object(forKey: key) == nil {
            store.set(true, forKey: key)
        }
        if firstThisLaunch { store.set(true, forKey: "sidebar.shut") }
    }
}

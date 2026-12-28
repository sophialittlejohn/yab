import Foundation
import Testing
@testable import Fast

/// SOB's tabless window: Yab's own settings, defaulted and put away at launch.
/// Each test has its own settings, thrown away after.
struct SOBTablessTests {
    private func withStore(_ body: (UserDefaults) -> Void) {
        let name = "sob.tabless.test.\(UUID().uuidString)"
        let store = UserDefaults(suiteName: name)!
        defer { store.removePersistentDomain(forName: name) }
        body(store)
    }

    @Test func freshProfileGetsTheTablessWindow() {
        withStore { store in
            SOBTabless.apply(to: store, firstThisLaunch: true)
            #expect(store.bool(forKey: "sidebar") == true)
            #expect(store.bool(forKey: "sidebar.shut") == true)
            #expect(FieldStyle.read(from: store) == .full)
            #expect(store.object(forKey: "field.compact") == nil)
        }
    }

    /// Registered defaults are the whole process's, not one store's: they
    /// reached Yab's own FieldStyleTests (2026-12-26). SOB's touch only the
    /// store it is given.
    @Test func anotherStoreIsUntouched() {
        withStore { store in
            SOBTabless.apply(to: store, firstThisLaunch: true)
            withStore { other in
                #expect(FieldStyle.read(from: other) == .full)
                #expect(other.object(forKey: "sidebar") == nil)
            }
        }
    }

    @Test(arguments: [FieldStyle.full, .compact, .arc])
    func herFieldStyleStays(_ style: FieldStyle) {
        withStore { store in
            style.save(to: store)
            SOBTabless.apply(to: store, firstThisLaunch: true)
            #expect(FieldStyle.read(from: store) == style)
        }
    }

    @Test func herStripStays() {
        withStore { store in
            store.set(false, forKey: "sidebar")
            SOBTabless.apply(to: store, firstThisLaunch: true)
            #expect(store.bool(forKey: "sidebar") == false)
        }
    }

    @Test func aColumnLeftOutIsShutAtLaunch() {
        withStore { store in
            store.set(false, forKey: "sidebar.shut")
            SOBTabless.apply(to: store, firstThisLaunch: true)
            #expect(store.bool(forKey: "sidebar.shut") == true)
        }
    }

    @Test func onlyTheFirstPrepareShutsTheColumn() {
        withStore { store in
            store.set(false, forKey: "sidebar.shut")
            SOBTabless.apply(to: store, firstThisLaunch: false)
            #expect(store.bool(forKey: "sidebar.shut") == false)
            #expect(FieldStyle.read(from: store) == .full)
        }
    }
}

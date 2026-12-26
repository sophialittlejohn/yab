import Testing
@testable import Fast

struct SOBHooksTests {
    @Test func sobFolderCompilesIntoTheApp() {
        #expect(SOBHooks.name == "SOB")
    }
}

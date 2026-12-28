import Foundation
import Testing
@testable import Fast

/// What SOB's pill says about the page: a lock and the site, or nothing.
struct SOBPillTests {
    @Test func httpsShowsALockAndTheHost() {
        #expect(SOBPill.content(address: URL(string: "https://www.github.com/pricing"), blank: false) == .init(secure: true, host: "github.com"))
    }

    @Test func httpShowsAnOpenLock() {
        #expect(SOBPill.content(address: URL(string: "http://example.com:8080/a"), blank: false) == .init(secure: false, host: "example.com"))
    }

    @Test func noSiteNoPill() {
        for address in ["file:///Users/x/a.pdf", "about:blank", "yab://settings", "https://"] {
            #expect(SOBPill.content(address: URL(string: address), blank: false) == nil, "\(address)")
        }
        #expect(SOBPill.content(address: nil, blank: false) == nil)
        #expect(SOBPill.content(address: URL(string: "https://github.com"), blank: true) == nil)
    }

    @Test func onlyALeadingWwwIsDropped() {
        #expect(SOBPill.content(address: URL(string: "https://wwwx.dev"), blank: false)?.host == "wwwx.dev")
        #expect(SOBPill.content(address: URL(string: "https://docs.www.dev"), blank: false)?.host == "docs.www.dev")
    }

    /// A certificate the page couldn't vouch for, or a site flagged as
    /// unsafe: no closed lock, though the address is https.
    @Test func anUntrustedSiteGetsNoClosedLock() {
        #expect(SOBPill.content(address: URL(string: "https://self-signed.example"), blank: false, untrusted: true)?.secure == false)
        #expect(SOBPill.content(address: URL(string: "https://self-signed.example"), blank: false, untrusted: false)?.secure == true)
    }

    /// Ask only where Yab's own chat would open: AI off, or nothing to chat
    /// with yet, and it isn't offered.
    @Test func askOnlyWhereTheChatOpens() {
        #expect(SOBPill.offersAsk(chats: true, panelExtension: nil))
        #expect(SOBPill.offersAsk(chats: false, panelExtension: "ext"))
        #expect(!SOBPill.offersAsk(chats: false, panelExtension: nil))
    }
}

import Foundation
import SwiftUI

/// SOB's pill (docs/superpowers/specs/2026-12-27-sob-glass-look-design.md):
/// over the page's top left, a lock, the site, and Ask. With no tabs and no
/// address bar on screen, it is what says where you are.
struct SOBPill: View {
    let browser: Browser
    let tab: Tab
    /// The column out over the page as a card: its own object, which the
    /// browser's observation doesn't carry (Browser.peek).
    @ObservedObject private var peek: SidePeek

    init(browser: Browser, tab: Tab) {
        self.browser = browser
        self.tab = tab
        _peek = ObservedObject(wrappedValue: browser.peek)
    }

    /// What the pill says: only a site reached over http or https has one.
    struct Content: Equatable {
        let secure: Bool
        /// The site's name, or for a page on this Mac's own server its whole
        /// address without the scheme.
        let host: String
        /// On this Mac's own server (Address.isLocal: localhost, *.localhost,
        /// *.test, the loopback).
        var local = false
    }

    /// `untrusted`: the page's certificate wasn't vouched for, or the site is
    /// flagged as unsafe; then the lock stays open, https or not.
    static func content(address: URL?, blank: Bool, untrusted: Bool = false) -> Content? {
        guard !blank, let address, let scheme = address.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = address.host(), !host.isEmpty else { return nil }
        let secure = scheme == "https" && !untrusted
        if Address.isLocal(address) {
            var whole = host + (address.port.map { ":\($0)" } ?? "")
            let path = address.path()
            if path != "/" { whole += path }
            if let query = address.query(), !query.isEmpty { whole += "?" + query }
            return Content(secure: secure, host: whole, local: true)
        }
        let shown = host.lowercased().hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return Content(secure: secure, host: shown)
    }

    /// Only while the address is nowhere else on screen: not with the bar
    /// over the page, nor with the column out, in its place or peeking.
    static func shows(barShown: Bool, columnOut: Bool) -> Bool {
        !barShown && !columnOut
    }

    /// Ask where Yab's own chat would open (Browser.toggleChat): with AI off,
    /// or nothing to chat with yet, it would do nothing.
    static func offersAsk(chats: Bool, panelExtension: String?) -> Bool {
        chats || panelExtension != nil
    }

    /// From the page's left edge: Glass's 82 from the window's edge, the page
    /// laid 8 in. Yab draws no window buttons over the page with the column
    /// put away (they come back with the column), so this is the mockup's
    /// place, not a clearance.
    static let leading: CGFloat = 74 // design: Glass mockup, 82 from the window's edge
    /// The widest the site's name goes before it shortens in the middle.
    static let widest: CGFloat = 240 // design: the pill never spans the page
    /// A dev address, port and path and all, gets more room.
    static let widestLocal: CGFloat = 480 // design: a dev address shown whole
    /// How much of the pill shows until the pointer is over it.
    static let idle: Double = 0.55

    @State private var hovered = false

    var body: some View {
        if Self.shows(barShown: browser.barShown, columnOut: browser.sideShown > 0 || peek.out),
           let content = Self.content(address: tab.address, blank: tab.isBlank,
                                                                   untrusted: tab.untrusted != nil || tab.flagged != nil) {
            let surface = HUD.surface(over: tab.under)
            let ink = HUD.ink(on: surface)
            HStack(spacing: 8) {
                Button { browser.pressOpenAddress() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: content.secure ? "lock.fill" : "lock.open")
                            .font(.system(size: 10, weight: .semibold))
                        Text(content.host)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: content.local ? Self.widestLocal : Self.widest, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(content.secure ? "\(content.host), secure. Edit address" : "\(content.host), not secure. Edit address")
                if Self.offersAsk(chats: AIUse.chats, panelExtension: browser.panelExtension) {
                    Rectangle().fill(HUD.rule).frame(width: 1, height: 12)
                    Button("Ask") { browser.toggleChat() }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background { HUD.plate(in: Capsule(), surface: surface) }
            .contentShape(Capsule())
            .opacity(hovered ? 1 : Self.idle)
            .onHover { inside in withAnimation(.easeOut(duration: 0.15)) { hovered = inside } }
            .fixedSize()
            .padding(.top, 8)
            .padding(.leading, Self.leading)
        }
    }
}

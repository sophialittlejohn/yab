import Foundation
import SwiftUI

/// SOB's pill (docs/superpowers/specs/2026-12-27-sob-glass-look-design.md):
/// over the page's top left, a lock, the site, and Ask. With no tabs and no
/// address bar on screen, it is what says where you are.
struct SOBPill: View {
    let browser: Browser
    let tab: Tab

    /// What the pill says: only a site reached over http or https has one.
    struct Content: Equatable {
        let secure: Bool
        let host: String
    }

    /// `untrusted`: the page's certificate wasn't vouched for, or the site is
    /// flagged as unsafe; then the lock stays open, https or not.
    static func content(address: URL?, blank: Bool, untrusted: Bool = false) -> Content? {
        guard !blank, let address, let scheme = address.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = address.host(), !host.isEmpty else { return nil }
        let shown = host.lowercased().hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return Content(secure: scheme == "https" && !untrusted, host: shown)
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

    var body: some View {
        if !browser.barShown, let content = Self.content(address: tab.address, blank: tab.isBlank,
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
                            .frame(maxWidth: Self.widest, alignment: .leading)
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
            .fixedSize()
            .padding(.top, 8)
            .padding(.leading, Self.leading)
        }
    }
}

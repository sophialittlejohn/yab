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

    static func content(address: URL?, blank: Bool) -> Content? {
        guard !blank, let address, let scheme = address.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = address.host(), !host.isEmpty else { return nil }
        let shown = host.lowercased().hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return Content(secure: scheme == "https", host: shown)
    }

    /// From the page's left edge, past where the window's buttons stand over
    /// it with the column put away (Glass: 82 from the window's edge, the
    /// page laid 8 in).
    static let leading: CGFloat = 74 // design: clears the window's buttons over the page
    /// The widest the site's name goes before it shortens in the middle.
    static let widest: CGFloat = 240 // design: the pill never spans the page

    var body: some View {
        if !browser.barShown, let content = Self.content(address: tab.address, blank: tab.isBlank) {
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
                Rectangle().fill(HUD.rule).frame(width: 1, height: 12)
                Button("Ask") { browser.toggleChat() }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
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

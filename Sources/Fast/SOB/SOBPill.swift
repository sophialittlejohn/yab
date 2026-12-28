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

    var body: some View {
        EmptyView()
    }
}

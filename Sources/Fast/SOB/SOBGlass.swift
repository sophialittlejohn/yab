import AppKit
import SwiftUI

/// SOB's Glass look (docs/superpowers/specs/2026-12-27-sob-glass-look-design.md):
/// Glass's backgrounds, a row of their own under Yab's presets in the Look
/// card. Colors from sophia-browser's src/shared/background.ts and the Glass
/// UI spec §5.1, each a main color and two more, worn from the top left.
/// Not a page of Yab's presets: its row pages by nine and its tests count
/// five pages.
enum SOBGlass {
    static let presets: [(name: String, preset: LookPresets.Preset)] = [
        ("Fog", .init(main: "CFD6E1", links: ["E7E9ED", "E6DCCF"])),
        ("Slate", .init(main: "64748B", links: ["94A3B8", "CBD5E1"])),
        ("Night", .init(main: "0F172A", links: ["1E293B", "3B4256"])),
        ("Sage", .init(main: "C7D6CC", links: ["E8EEE9", "C9D8E4"])),
        ("Sand", .init(main: "E9DCCB", links: ["F5EFE7", "D9C7B3"])),
    ]
}

/// The Glass dots, drawn as Yab's preset row draws its own, picked the same way.
struct SOBGlassRow: View {
    let pick: (LookPresets.Preset) -> Void

    var body: some View {
        HStack(spacing: LookPresetRow.gap) {
            ForEach(SOBGlass.presets, id: \.name) { glass in
                Button { pick(glass.preset) } label: {
                    Circle()
                        .fill(LinearGradient(colors: Self.colors(glass.preset), startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(Circle().strokeBorder(.black.opacity(0.12), lineWidth: 1.5))
                        .frame(width: LookPresetRow.dot, height: LookPresetRow.dot)
                        .contentShape(Circle())
                }
                .buttonStyle(PressStyle(scale: 0.92))
                .accessibilityLabel(glass.name)
            }
        }
    }

    /// As LookPresetRow's dot: the main color, then the others the other way round.
    private static func colors(_ preset: LookPresets.Preset) -> [Color] {
        let main = Color(nsColor: NSColor(hex: preset.main) ?? .gray)
        return [main] + preset.links.compactMap(NSColor.init(hex:)).map { Color(nsColor: $0) }.reversed()
    }
}

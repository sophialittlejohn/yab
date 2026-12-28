import Testing
@testable import Fast

/// SOB's Glass look: Glass's backgrounds as a row of their own in the Look
/// card. Yab's preset pages stay its own (LookCardTests counts them).
struct SOBGlassTests {
    @Test func theFiveGlassBackgrounds() {
        #expect(SOBGlass.presets.map(\.name) == ["Fog", "Slate", "Night", "Sage", "Sand"])
        #expect(SOBGlass.presets.map(\.preset) == [
            .init(main: "CFD6E1", links: ["E7E9ED", "E6DCCF"]),
            .init(main: "64748B", links: ["94A3B8", "CBD5E1"]),
            .init(main: "0F172A", links: ["1E293B", "3B4256"]),
            .init(main: "C7D6CC", links: ["E8EEE9", "C9D8E4"]),
            .init(main: "E9DCCB", links: ["F5EFE7", "D9C7B3"]),
        ])
    }

    @Test func yabsPresetPagesAreUntouched() {
        #expect(LookPresets.pages.count == 5)
        #expect(LookPresets.pages.first?.name == "Colors")
        #expect(!LookPresets.all.contains { $0.preset == SOBGlass.presets[0].preset })
    }
}

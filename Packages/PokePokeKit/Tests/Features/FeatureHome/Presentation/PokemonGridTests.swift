import Testing

@testable import FeatureHome

@MainActor
@Test("grid adapts its columns")
func grid() { #expect(pokemonGridColumns.count == 1) }

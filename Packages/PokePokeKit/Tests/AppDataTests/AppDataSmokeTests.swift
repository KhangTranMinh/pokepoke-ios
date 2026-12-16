import Foundation
import Testing
@testable import AppData

@Test("fixture files are readable")
func fixtureReadable() throws {
    let url = try #require(Bundle.module.url(forResource: "placeholder", withExtension: "json", subdirectory: "Fixtures"))
    #expect(try Data(contentsOf: url).count > 0)
}

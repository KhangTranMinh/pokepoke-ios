import Foundation
import Testing
import Types

@testable import Localization

@Test("looks up both languages with arguments")
func lookup() {
    #expect(L10n.string("home_tab", language: "en") == "Home")
    #expect(L10n.string("home_tab", language: "vi") == "Trang chủ")
    #expect(L10n.string("home_search_not_found", language: "en", ["abc"]) == "No Pokémon named \"abc\"")
    #expect(L10n.string("ui_error_server_message", language: "en", [503]).contains("503"))
}

@Test("error text uses the server code when known")
func errorText() {
    #expect(AppError.noConnection.title(language: "en") == "No connection")
    #expect(
        AppError.server(status: 409, code: "favourite_limit_reached").message(language: "en")
            == L10n.string("error_favourite_limit_reached_message", language: "en"))
    #expect(AppError.server(status: 500, code: "something_new").title(language: "en") == "Server error")
}

@Test("every key has a non-empty English and Vietnamese value")
func allKeysTranslated() throws {
    func table(_ language: String) throws -> [String: String] {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let url = URL(fileURLWithPath: path).appendingPathComponent("Localizable.strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }
    let en = try table("en"), vi = try table("vi")
    #expect(en.count > 100)
    #expect(Set(en.keys) == Set(vi.keys))
    #expect(en.values.allSatisfy { !$0.isEmpty } && vi.values.allSatisfy { !$0.isEmpty })
}

@Test("storage, invalid data and generic server errors use the fallback texts")
func fallbackErrorText() {
    let unknown = L10n.string("ui_error_unknown_message", language: "en")
    #expect(AppError.storage.message(language: "en") == unknown)
    #expect(AppError.invalidData.message(language: "en") == unknown)
    let server = AppError.server(status: 500, code: nil)
    #expect(server.message(language: "en") == L10n.string("ui_error_server_message", language: "en", [500]))
    #expect(server.message(language: "en").contains("500"))
    #expect(server.title(language: "vi") == L10n.string("ui_error_server_title", language: "vi"))
}

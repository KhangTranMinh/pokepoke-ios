import Foundation
import Testing

@testable import AppUpdateDomain

@Test("only https update URLs are accepted")
func updateURL() {
    #expect(UpdateURL.parse("https://example.com/a") == URL(string: "https://example.com/a"))
    #expect(UpdateURL.parse("http://example.com") == nil)
    #expect(UpdateURL.parse("javascript:alert(1)") == nil)
    #expect(UpdateURL.parse(nil) == nil)
}

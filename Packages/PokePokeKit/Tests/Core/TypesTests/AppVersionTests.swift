import Testing
import Types

@Test(
    "compares the numeric triple and ignores suffixes",
    arguments: [
        ("1.10.0", "1.9.0", 1), ("1.9.0", "1.10.0", -1), ("2.0.0", "1.99.99", 1), ("1.2.3", "1.2.3", 0),
        ("1.2.4", "1.2.3", 1), ("1.6.0-beta", "1.6.0", 0), ("1.6.0+42", "1.6.0-dev", 0), ("0.1.0", "0.0.0", 1),
    ])
func compare(left: String, right: String, order: Int) throws {
    let lhs = try #require(AppVersion(left))
    let rhs = try #require(AppVersion(right))
    #expect((lhs < rhs) == (order < 0))
    #expect((lhs > rhs) == (order > 0))
    #expect((lhs == rhs) == (order == 0))
}

@Test(
    "rejects anything that is not MAJOR.MINOR.PATCH",
    arguments: [
        "", "1", "1.2", "1.2.3.4", "v1.2.3", "1..3", "1.2.x", "-1.2.3", "1.2.3 ", "١.٢.٣",
        "1.2.3-" + String(repeating: "a", count: 64),
    ])
func invalid(text: String) {
    #expect(AppVersion(text) == nil)
}

import TestSupport
import Testing

@testable import Storage

@Test("InMemorySecureStore stores, removes and clears values")
func secureStoreRoundTrip() throws {
    let store = InMemorySecureStore()
    try store.set("a", "k1")
    try store.set("b", "k2")
    #expect(try store.string("k1") == "a")
    try store.set(nil, "k1")
    #expect(try store.string("k1") == nil)
    try store.removeAll()
    #expect(try store.string("k2") == nil)
}

@Test("InMemorySecureStore throws the injected failure on every call, until cleared")
func secureStoreFail() throws {
    let store = InMemorySecureStore()
    let failure = KeychainError(status: -25300)
    store.fail(with: failure)
    #expect(throws: failure) { try store.string("k") }
    #expect(throws: failure) { try store.set("v", "k") }
    #expect(throws: failure) { try store.removeAll() }
    store.fail(with: nil)
    try store.set("v", "k")
    #expect(try store.string("k") == "v")
}

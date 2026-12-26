import Testing

@testable import ServerRules

@Test("device name keeps printable ASCII only")
func deviceName() {
    #expect(ClientHeaders.deviceName(environment: ["SIMULATOR_DEVICE_NAME": "iPhone 17"], model: "iPhone") == "iPhone 17 (Simulator)")
    #expect(ClientHeaders.deviceName(environment: [:], model: "  ") == "iPhone")
}

@Test("device name is cut to 64 characters")
func deviceNameTruncated() {
    let long = String(repeating: "A", count: 100)
    let name = ClientHeaders.deviceName(environment: [:], model: long)
    #expect(name.count == 64)
    #expect(name == String(repeating: "A", count: 64))
}

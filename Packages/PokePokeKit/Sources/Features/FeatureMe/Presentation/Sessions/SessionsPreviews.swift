import AuthDomain
import Foundation
import SwiftUI

private let previewDevices = [
    DeviceSession(
        id: "a", deviceName: "iPhone 18 Pro (Simulator)", createdAt: Date(timeIntervalSince1970: 1_766_000_000),
        lastUsedAt: Date(timeIntervalSince1970: 1_766_100_000), isCurrent: true),
    DeviceSession(
        id: "b", deviceName: "", createdAt: Date(timeIntervalSince1970: 1_765_000_000),
        lastUsedAt: Date(timeIntervalSince1970: 1_765_500_000), isCurrent: false),
]

#Preview("Sessions") { NavigationStack { SessionsList(devices: previewDevices, revokingId: nil, onRevoke: { _ in }) } }

#Preview("Sessions revoking dark") {
    NavigationStack { SessionsList(devices: previewDevices, revokingId: "b", onRevoke: { _ in }) }.preferredColorScheme(.dark)
}

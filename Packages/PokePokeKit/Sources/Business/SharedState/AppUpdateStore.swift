import Domain
import Foundation
import Observation
import Types
import os

/// Cổng phiên bản (api.md §12), dùng chung toàn app. Đã `required` thì giữ nguyên tới khi mở lại app.
@MainActor @Observable
public final class AppUpdateStore {
    public enum Status: Equatable, Sendable { case upToDate, available, required }

    public private(set) var status = Status.upToDate
    /// nil = server chưa cấu hình: màn / banner chỉ hiện thông báo.
    public private(set) var updateURL: URL?
    private var isBannerDismissed = false

    public var isUpdateRequired: Bool { status == .required }
    public var showsBanner: Bool { status == .available && !isBannerDismissed }

    @ObservationIgnored private let repository: any AppConfigRepository
    @ObservationIgnored private let currentVersion: AppVersion?
    private let log = Logger(subsystem: "pokepoke", category: "AppUpdate")

    public init(repository: any AppConfigRepository, currentVersion: String) {
        self.repository = repository
        self.currentVersion = AppVersion(currentVersion)
    }

    /// Lúc mở app. Lỗi → bỏ qua (chỉ log), app chạy bình thường.
    public func check() async {
        do throws(AppError) {
            apply(try await repository.updateInfo())
        } catch .cancelled {
        } catch {
            log.error("app-config lỗi: \(String(describing: error))")
        }
    }

    /// Một request bất kỳ nhận `426 update_required`.
    public func requireUpdate(updateURL: URL?) {
        status = .required
        if let updateURL { self.updateURL = updateURL }
    }

    public func dismissBanner() { isBannerDismissed = true }

    private func apply(_ info: AppUpdateInfo) {
        if let url = info.updateURL { updateURL = url }
        guard status != .required, let current = currentVersion else { return }  // 426 đến trước: không gỡ chặn
        if let minimum = AppVersion(info.minVersion), current < minimum {
            status = .required
        } else if let latest = info.latestVersion.flatMap(AppVersion.init), current < latest {
            status = .available
        }
    }
}

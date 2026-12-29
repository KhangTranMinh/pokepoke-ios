import Foundation

let collectionChannelName = "com.khangtm.pokepoke/collection/v2"

/// Câu trả lời cho một lời gọi của trang, chưa dính kiểu của Flutter để test được.
enum CollectionReply: Equatable {
    case done
    case config(CollectionConfig)
    case response(CollectionHostResponse)
    case failure(code: String)
    case notImplemented
}

/// Phía native của kênh (docs/host-api.md).
@MainActor
final class CollectionBridge {
    var config: CollectionConfig
    private let hostApi: any CollectionHostApi
    private let onClose: @MainActor () -> Void
    private let onScreenViewed: @MainActor (String) -> Void
    private var tasks: [UUID: Task<Void, Never>] = [:]
    private var isClosed = false

    init(
        hostApi: any CollectionHostApi, config: CollectionConfig,
        onClose: @escaping @MainActor () -> Void, onScreenViewed: @escaping @MainActor (String) -> Void
    ) {
        self.hostApi = hostApi
        self.config = config
        self.onClose = onClose
        self.onScreenViewed = onScreenViewed
    }

    /// `reply` được gọi nhiều nhất một lần; trang đã đóng thì không gọi.
    func handle(method: String, arguments: Any?, reply: @escaping @MainActor (CollectionReply) -> Void) {
        guard !isClosed else { return }
        let values = arguments as? [String: Any]
        switch method {
        case "ready":
            reply(.config(config))
        case "send":
            send(values, reply: reply)
        case "close":
            reply(.done)
            onClose()
        case "screenViewed":
            reply(.done)
            if let screen = values?["screen"] as? String { onScreenViewed(screen) }
        case "canGoBack":
            reply(.done)  // iOS không có back hệ thống.
        default:
            reply(.notImplemented)
        }
    }

    /// Trang đóng: huỷ mọi request đang chạy, bỏ mọi lời gọi sau đó.
    func close() {
        isClosed = true
        for task in tasks.values { task.cancel() }
        tasks = [:]
    }

    private func send(_ values: [String: Any]?, reply: @escaping @MainActor (CollectionReply) -> Void) {
        guard let method = values?["method"] as? String, let path = values?["path"] as? String else {
            reply(.failure(code: "failure"))
            return
        }
        let body = values?["body"] as? String
        let id = UUID()
        tasks[id] = Task { @MainActor [weak self, hostApi] in
            let answer: CollectionReply
            do {
                answer = .response(try await hostApi.send(method: method, path: path, body: body))
            } catch is CollectionNetworkError {
                answer = .failure(code: "network")
            } catch {
                answer = .failure(code: "failure")
            }
            // Đã huỷ (trang đóng) thì không trả lời.
            guard !Task.isCancelled else { return }
            self?.tasks[id] = nil
            reply(answer)
        }
    }
}

extension CollectionConfig {
    var flutterValue: [String: Any] {
        [
            "language": language,
            "darkTheme": darkTheme,
            "colors": colors.flutterValue,
            "startPath": startPath,
            "showBadge": showBadge,
        ]
    }
}

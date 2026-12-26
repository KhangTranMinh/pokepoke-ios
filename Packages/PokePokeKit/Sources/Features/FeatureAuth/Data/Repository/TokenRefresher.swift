import Networking

/// Single-flight: nhiều request cùng gặp `token_expired` chờ chung một lần refresh.
actor TokenRefresher {
    private var running: Task<TokenRefreshResult, Never>?

    func run(_ work: @escaping @Sendable () async -> TokenRefreshResult) async -> TokenRefreshResult {
        if let running { return await running.value }
        let task = Task { await work() }
        running = task
        let result = await task.value
        running = nil
        return result
    }
}

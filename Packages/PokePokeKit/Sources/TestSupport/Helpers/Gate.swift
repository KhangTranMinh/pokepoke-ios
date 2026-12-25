/// Cổng chặn một key cho tới khi `open()` — test hai lời gọi chồng nhau.
public actor Gate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    public init() {}
    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { waiters.append($0) }
    }
    public func open() { isOpen = true; for waiter in waiters { waiter.resume() }; waiters = [] }
}

@MainActor
public final class BNSnackBarManager {
    public init() {
    }

    private var itemQueue: [BNSnackBarItem] = []
    private var displayTask: Task<Void, Never>?
    private let hideAnimationDuration: Duration = .milliseconds(300)
    private let itemSpacingDuration: Duration = .milliseconds(100)

    deinit {
        displayTask?.cancel()
    }

    public var currentItem: BNSnackBarItem = .empty

    public var barState: BNSnackBarState = .inactive

    public var onChange: ((BNSnackBarItem, BNSnackBarState) -> Void)?

    public func addItem(_ item: BNSnackBarItem) {
        if displayTask != nil {
            itemQueue.append(item)
        } else {
            currentItem = item
            show()
        }
    }

    public func dismissCurrent() {
        displayTask?.cancel()
        displayTask = nil
        currentItem = .empty
        barState = .inactive
        onChange?(currentItem, barState)
        if !itemQueue.isEmpty {
            currentItem = itemQueue.removeFirst()
            show()
        }
    }

    public func show() {
        guard displayTask == nil else { return }
        let duration = currentItem.duration
        barState = .active
        displayTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: duration)
                guard let self else { return }
                barState = .inactive
                onChange?(currentItem, barState)
                try await Task.sleep(for: hideAnimationDuration)
                currentItem = .empty
                onChange?(currentItem, barState)
                try await Task.sleep(for: itemSpacingDuration)
                displayTask = nil
                if !itemQueue.isEmpty {
                    currentItem = itemQueue.removeFirst()
                    show()
                }
            } catch {
                // Cancellation is managed by dismissCurrent or deinit.
            }
        }
        onChange?(currentItem, barState)
    }
}

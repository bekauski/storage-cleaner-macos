import Foundation

final class WorkQueue<Item>: @unchecked Sendable {
    private let condition = NSCondition()
    private var pending: [Item]
    private var busyWorkers = 0

    init(initial: [Item]) { pending = initial }

    func next() -> Item? {
        condition.lock()
        defer { condition.unlock() }
        while pending.isEmpty {
            if busyWorkers == 0 { return nil }
            condition.wait()
        }
        busyWorkers += 1
        return pending.removeLast()
    }

    func finish(adding items: [Item]) {
        condition.lock()
        defer { condition.unlock() }
        pending.append(contentsOf: items)
        busyWorkers -= 1
        if !items.isEmpty || busyWorkers == 0 { condition.broadcast() }
    }
}

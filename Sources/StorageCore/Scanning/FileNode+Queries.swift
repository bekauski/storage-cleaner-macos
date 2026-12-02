extension FileNode {
    public func hotspots(minimumSize: Int64, limit: Int) -> [FileNode] {
        var found: [FileNode] = []
        var pending: [FileNode] = [self]
        while let node = pending.popLast() {
            let large = node.children.prefix { $0.size >= minimumSize }.filter { $0.kind != .unaccounted }
            if large.isEmpty {
                if node.size >= minimumSize { found.append(node) }
            } else {
                pending.append(contentsOf: large)
            }
        }
        return Array(found.sorted { $0.size > $1.size }.prefix(limit))
    }

    public func largeFiles(minimumSize: Int64, limit: Int = 2_000) -> [FileNode] {
        var found: [FileNode] = []
        var pending: [FileNode] = [self]
        while let node = pending.popLast() {
            for child in node.children {
                guard child.size >= minimumSize else { break }
                switch child.kind {
                case .file: found.append(child)
                case .directory: pending.append(child)
                case .unaccounted: break
                }
            }
        }
        return Array(found.sorted { $0.size > $1.size }.prefix(limit))
    }

    public func descendant(atPath path: String) -> FileNode? {
        let base = PathUtilities.canonical(self.path)
        let target = PathUtilities.canonical(path)
        guard PathUtilities.isPath(target, inside: base) else { return nil }
        let relative = target.dropFirst(base.count).split(separator: "/")
        var node = self
        for component in relative {
            guard let next = node.child(named: String(component)) else { return nil }
            node = next
        }
        return node
    }
}

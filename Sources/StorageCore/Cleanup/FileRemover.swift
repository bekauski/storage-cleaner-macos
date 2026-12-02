import Foundation

public enum FileRemover {
    public static func remove(_ targets: [RemovalTarget], mode: RemovalMode) async -> RemovalReport {
        let outcomes = await Parallel.map(targets) { target -> String? in
            if let refusal = SafetyGuard.refusalReason(for: target.path) { return refusal }
            let url = URL(fileURLWithPath: target.path)
            do {
                switch mode {
                case .moveToTrash: try FileManager.default.trashItem(at: url, resultingItemURL: nil)
                case .deletePermanently: try FileManager.default.removeItem(at: url)
                }
                return nil
            } catch CocoaError.fileNoSuchFile {
                return nil
            } catch {
                return (error as NSError).localizedFailureReason ?? error.localizedDescription
            }
        }

        var report = RemovalReport()
        for (target, failure) in zip(targets, outcomes) {
            if let failure {
                report.failures.append(RemovalFailure(path: target.path, reason: failure))
            } else {
                report.removedPaths.append(target.path)
                report.removedBytes += target.size
            }
        }
        return report
    }
}

import Foundation
import StressApplication

public struct LocalStore: SnapshotStore {
    public enum StoreError: Error { case unsupportedSchema, backupExclusionFailed }
    public let directory: URL
    private var file: URL { directory.appendingPathComponent("snapshot-v1.json") }

    public init(directory: URL) { self.directory = directory }

    public static func appDirectory(for mode: String) throws -> URL {
        try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                   appropriateFor: nil, create: false)
            .appendingPathComponent("StressMonitor", isDirectory: true)
            .appendingPathComponent(mode, isDirectory: true)
    }

    public func load() throws -> Snapshot {
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return Snapshot()
        }
        let snapshot = try JSONDecoder().decode(Snapshot.self, from: data)
        guard snapshot.schema == 1 else { throw StoreError.unsupportedSchema }
        return snapshot
    }

    public func save(_ snapshot: Snapshot) throws {
        // DC-09. Each revision, including its cursors, is committed in one atomic file replacement.
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var protectedDirectory = directory
        var resources = URLResourceValues()
        resources.isExcludedFromBackup = true
        try protectedDirectory.setResourceValues(resources)
        #if os(iOS)
        guard try protectedDirectory.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true else {
            throw StoreError.backupExclusionFailed
        }
        try JSONEncoder().encode(snapshot).write(to: file, options: [.atomic, .completeFileProtection])
        #else
        try JSONEncoder().encode(snapshot).write(to: file, options: [.atomic])
        #endif
    }
}

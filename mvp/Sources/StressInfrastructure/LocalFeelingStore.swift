import Foundation
import StressApplication
import StressDomain

/// BR-25, DC-12. Feelings on this iPhone only: the same atomic, protected, backup-excluded file handling as
/// `LocalStore`, in their own directory. Never synced, exported or written to HealthKit.
public struct LocalFeelingStore: FeelingStore {
    public enum StoreError: Error { case backupExclusionFailed }
    public let directory: URL
    private var file: URL { directory.appendingPathComponent("feelings-v1.json") }

    public init(directory: URL) { self.directory = directory }

    public func load() throws -> [FeelingEntry] {
        do {
            return try JSONDecoder().decode([FeelingEntry].self, from: Data(contentsOf: file))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return []
        }
    }

    public func save(_ entries: [FeelingEntry]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var protectedDirectory = directory
        var resources = URLResourceValues()
        resources.isExcludedFromBackup = true
        try protectedDirectory.setResourceValues(resources)
        #if os(iOS)
        guard try protectedDirectory.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true else {
            throw StoreError.backupExclusionFailed
        }
        try JSONEncoder().encode(entries).write(to: file, options: [.atomic, .completeFileProtection])
        #else
        try JSONEncoder().encode(entries).write(to: file, options: [.atomic])
        #endif
    }
}

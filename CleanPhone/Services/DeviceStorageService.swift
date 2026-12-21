import Foundation
import UIKit

@MainActor
final class DeviceStorageService: ObservableObject {
    @Published var snapshot: StorageSnapshot = StorageSnapshot(totalBytes: 0, availableBytes: 0)
    @Published var deviceName: String = UIDevice.current.name
    @Published var systemVersion: String = "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"

    init() {
        refresh()
    }

    func refresh() {
        let fileURL = URL(fileURLWithPath: NSHomeDirectory() as String)
        do {
            let values = try fileURL.resourceValues(forKeys: [
                .volumeTotalCapacityKey,
                .volumeAvailableCapacityForImportantUsageKey,
                .volumeAvailableCapacityKey
            ])
            let total = Int64(values.volumeTotalCapacity ?? 0)
            let available: Int64
            if let important = values.volumeAvailableCapacityForImportantUsage {
                available = important
            } else {
                available = Int64(values.volumeAvailableCapacity ?? 0)
            }
            snapshot = StorageSnapshot(totalBytes: total, availableBytes: available)
        } catch {
            snapshot = StorageSnapshot(totalBytes: 0, availableBytes: 0)
        }
    }
}

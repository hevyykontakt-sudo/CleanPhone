import Foundation
import Photos
import Contacts

struct StorageSnapshot {
    let totalBytes: Int64
    let availableBytes: Int64

    var usedBytes: Int64 {
        max(0, totalBytes - availableBytes)
    }

    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(usedBytes) / Double(totalBytes)))
    }

    var usedPercentageText: String {
        "\(Int((usedFraction * 100).rounded()))%"
    }

    static func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

enum PhotoCategory: String, CaseIterable, Identifiable {
    case screenshots = "Zrzuty ekranu"
    case largeVideos = "Duże filmy"
    case recentPhotos = "Ostatnie zdjęcia"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .screenshots: return "camera.viewfinder"
        case .largeVideos: return "video.fill"
        case .recentPhotos: return "photo.stack"
        }
    }
}

struct CleanablePhotoItem: Identifiable, Hashable {
    let id: String
    let asset: PHAsset
    let fileSize: Int64
    let creationDate: Date?
    let isVideo: Bool

    static func == (lhs: CleanablePhotoItem, rhs: CleanablePhotoItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

struct DuplicateContactGroup: Identifiable {
    let id: String
    let displayName: String
    let contacts: [CNContact]
}

import Foundation
import Photos
import UIKit

@MainActor
final class PhotoCleanerService: ObservableObject {
    @Published var authorizationStatus: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published var screenshots: [CleanablePhotoItem] = []
    @Published var largeVideos: [CleanablePhotoItem] = []
    @Published var recentPhotos: [CleanablePhotoItem] = []
    @Published var isScanning: Bool = false
    @Published var lastError: String?

    var totalReclaimableBytes: Int64 {
        let screenshotBytes = screenshots.reduce(Int64(0)) { $0 + $1.fileSize }
        let videoBytes = largeVideos.reduce(Int64(0)) { $0 + $1.fileSize }
        return screenshotBytes + videoBytes
    }

    func requestAccessAndScan() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        authorizationStatus = status
        guard status == .authorized || status == .limited else {
            screenshots = []
            largeVideos = []
            recentPhotos = []
            return
        }
        await scanLibrary()
    }

    func scanLibrary() async {
        guard !isScanning else { return }
        isScanning = true
        lastError = nil

        let result = await Task.detached(priority: .userInitiated) { () -> ([CleanablePhotoItem], [CleanablePhotoItem], [CleanablePhotoItem]) in
            let fetchOptions = PHFetchOptions()
            fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]

            let screenshotOptions = PHFetchOptions()
            screenshotOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            screenshotOptions.predicate = NSPredicate(format: "(mediaSubtype & %d) != 0", PHAssetMediaSubtype.photoScreenshot.rawValue)
            let screenshotAssets = PHAsset.fetchAssets(with: .image, options: screenshotOptions)
            let screenshots = Self.extractItems(from: screenshotAssets, limit: 120)

            let videoOptions = PHFetchOptions()
            videoOptions.sortDescriptors = [NSSortDescriptor(key: "duration", ascending: false)]
            let videoAssets = PHAsset.fetchAssets(with: .video, options: videoOptions)
            let videos = Self.extractItems(from: videoAssets, limit: 60)
                .sorted { $0.fileSize > $1.fileSize }

            let recentAssets = PHAsset.fetchAssets(with: .image, options: fetchOptions)
            let recents = Self.extractItems(from: recentAssets, limit: 80)

            return (screenshots, videos, recents)
        }.value

        screenshots = result.0
        largeVideos = result.1
        recentPhotos = result.2
        isScanning = false
    }

    func delete(items: [CleanablePhotoItem]) async -> Bool {
        guard !items.isEmpty else { return true }
        let assetsToDelete = items.map(\.asset) as NSArray
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assetsToDelete)
            }
            let deletedIDs = Set(items.map(\.id))
            screenshots.removeAll { deletedIDs.contains($0.id) }
            largeVideos.removeAll { deletedIDs.contains($0.id) }
            recentPhotos.removeAll { deletedIDs.contains($0.id) }
            return true
        } catch {
            lastError = "Nie udało się usunąć wybranych elementów: \(error.localizedDescription)"
            return false
        }
    }

    nonisolated private static func extractItems(from fetchResult: PHFetchResult<PHAsset>, limit: Int) -> [CleanablePhotoItem] {
        var items: [CleanablePhotoItem] = []
        let count = min(fetchResult.count, limit)
        items.reserveCapacity(count)

        for index in 0..<count {
            let asset = fetchResult.object(at: index)
            let size = estimatedSize(for: asset)
            items.append(
                CleanablePhotoItem(
                    id: asset.localIdentifier,
                    asset: asset,
                    fileSize: size,
                    creationDate: asset.creationDate,
                    isVideo: asset.mediaType == .video
                )
            )
        }
        return items
    }

    nonisolated private static func estimatedSize(for asset: PHAsset) -> Int64 {
        let resources = PHAssetResource.assetResources(for: asset)
        if let first = resources.first,
           let unsignedSize = first.value(forKey: "fileSize") as? CLong {
            return Int64(unsignedSize)
        }
        return 0
    }
}

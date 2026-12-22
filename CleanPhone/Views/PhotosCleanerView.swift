import SwiftUI
import Photos

struct PhotosCleanerView: View {
    @EnvironmentObject private var photoService: PhotoCleanerService
    @EnvironmentObject private var storageService: DeviceStorageService
    @State private var selectedCategory: PhotoCategory = .screenshots
    @State private var selectedIDs: Set<String> = []
    @State private var isDeleting: Bool = false

    private var activeItems: [CleanablePhotoItem] {
        switch selectedCategory {
        case .screenshots: return photoService.screenshots
        case .largeVideos: return photoService.largeVideos
        case .recentPhotos: return photoService.recentPhotos
        }
    }

    private var allSelected: Bool {
        !activeItems.isEmpty && selectedIDs.count == activeItems.count
    }

    private var selectedBytes: Int64 {
        activeItems
            .filter { selectedIDs.contains($0.id) }
            .reduce(Int64(0)) { $0 + $1.fileSize }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Kategoria", selection: $selectedCategory) {
                    ForEach(PhotoCategory.allCases) { category in
                        Text(category.rawValue).tag(category)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .onChange(of: activeItems.map(\.id)) { ids in
                    selectedIDs.formIntersection(ids)
                }
                .onChange(of: selectedCategory) { _ in
                    selectedIDs.removeAll()
                }

                if !activeItems.isEmpty && (photoService.authorizationStatus == .authorized || photoService.authorizationStatus == .limited) {
                    HStack {
                        Button {
                            if allSelected {
                                selectedIDs.removeAll()
                            } else {
                                selectedIDs = Set(activeItems.map(\.id))
                            }
                        } label: {
                            Label(
                                allSelected ? "Odznacz wszystko" : "Zaznacz wszystko (\(activeItems.count))",
                                systemImage: allSelected ? "checkmark.circle.fill" : "circle"
                            )
                            .font(.subheadline.weight(.medium))
                        }

                        Spacer()

                        if !selectedIDs.isEmpty {
                            Text(StorageSnapshot.formatBytes(selectedBytes))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal)
                }

                if photoService.authorizationStatus != .authorized && photoService.authorizationStatus != .limited {
                    VStack(spacing: 12) {
                        Image(systemName: "photo.badge.exclamationmark")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("Zezwól na dostęp do Zdjęć, aby przeskanować zrzuty ekranu i duże filmy.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                        Button("Przyznaj dostęp i skanuj") {
                            Task { await photoService.requestAccessAndScan() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(32)
                    Spacer()
                } else if photoService.isScanning {
                    Spacer()
                    ProgressView("Skanowanie biblioteki zdjęć...")
                    Spacer()
                } else if activeItems.isEmpty {
                    Spacer()
                    Text("Brak elementów w tej kategorii.")
                        .foregroundStyle(.secondary)
                    Spacer()
                } else {
                    List(activeItems) { item in
                        HStack(spacing: 12) {
                            Image(systemName: selectedIDs.contains(item.id) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selectedIDs.contains(item.id) ? Color.accentColor : .secondary)
                                .font(.title3)

                            AssetThumbnailView(asset: item.asset)
                                .frame(width: 56, height: 56)
                                .clipShape(RoundedRectangle(cornerRadius: 8))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.isVideo ? "Wideo" : "Zdjęcie")
                                    .font(.headline)
                                if let date = item.creationDate {
                                    Text(date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer()

                            Text(StorageSnapshot.formatBytes(item.fileSize))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if selectedIDs.contains(item.id) {
                                selectedIDs.remove(item.id)
                            } else {
                                selectedIDs.insert(item.id)
                            }
                        }
                    }
                    .listStyle(.plain)
                }

                if !selectedIDs.isEmpty {
                    Button(role: .destructive) {
                        Task {
                            isDeleting = true
                            let toDelete = activeItems.filter { selectedIDs.contains($0.id) }
                            let ok = await photoService.delete(items: toDelete)
                            if ok {
                                selectedIDs.removeAll()
                                storageService.refresh()
                            }
                            isDeleting = false
                        }
                    } label: {
                        HStack {
                            if isDeleting { ProgressView().tint(.white) }
                            Text("Usuń zaznaczone (\(selectedIDs.count)) • \(StorageSnapshot.formatBytes(selectedBytes))")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.red)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                    .disabled(isDeleting)
                }
            }
            .navigationTitle("Czyszczenie zdjęć")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await photoService.requestAccessAndScan() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
        }
    }
}

private struct AssetThumbnailView: View {
    let asset: PHAsset
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color(.tertiarySystemFill)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: asset.mediaType == .video ? "video" : "photo")
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            let manager = PHImageManager.default()
            let options = PHImageRequestOptions()
            options.deliveryMode = .opportunistic
            options.isNetworkAccessAllowed = true
            manager.requestImage(
                for: asset,
                targetSize: CGSize(width: 120, height: 120),
                contentMode: .aspectFill,
                options: options
            ) { result, _ in
                if let result {
                    DispatchQueue.main.async { self.image = result }
                }
            }
        }
    }
}

import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var storageService: DeviceStorageService
    @EnvironmentObject private var photoService: PhotoCleanerService
    @EnvironmentObject private var contactsService: ContactsCleanerService

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    storageRingCard

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                        statCard(
                            title: "Zrzuty ekranu",
                            value: "\(photoService.screenshots.count)",
                            subtitle: "Do przejrzenia",
                            icon: "camera.viewfinder",
                            color: .blue
                        )
                        statCard(
                            title: "Duże filmy",
                            value: "\(photoService.largeVideos.count)",
                            subtitle: "Najcięższe pliki",
                            icon: "video.fill",
                            color: .purple
                        )
                        statCard(
                            title: "Duplikaty kontaktów",
                            value: "\(contactsService.duplicateGroups.count)",
                            subtitle: "Grupy nazw",
                            icon: "person.2.fill",
                            color: .orange
                        )
                        statCard(
                            title: "Do odzyskania",
                            value: StorageSnapshot.formatBytes(photoService.totalReclaimableBytes),
                            subtitle: "Szacunkowo",
                            icon: "sparkles",
                            color: .green
                        )
                    }

                    Button {
                        Task {
                            storageService.refresh()
                            await photoService.requestAccessAndScan()
                            await contactsService.requestAccessAndScan()
                        }
                    } label: {
                        HStack {
                            if photoService.isScanning || contactsService.isScanning {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "magnifyingglass.circle.fill")
                            }
                            Text(photoService.isScanning || contactsService.isScanning ? "Skanowanie..." : "Uruchom szybkie skanowanie")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(photoService.isScanning || contactsService.isScanning)
                }
                .padding()
            }
            .navigationTitle("CleanPhone")
            .onAppear {
                storageService.refresh()
            }
        }
    }

    private var storageRingCard: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 16)
                Circle()
                    .trim(from: 0, to: storageService.snapshot.usedFraction)
                    .stroke(
                        AngularGradient(
                            colors: [.blue, .cyan, .indigo],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.6), value: storageService.snapshot.usedFraction)

                VStack(spacing: 4) {
                    Text(storageService.snapshot.usedPercentageText)
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                    Text("Zajęte")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 150, height: 150)

            HStack {
                VStack(alignment: .leading) {
                    Text("Użyte")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(StorageSnapshot.formatBytes(storageService.snapshot.usedBytes))
                        .font(.headline)
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text("Wolne")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(StorageSnapshot.formatBytes(storageService.snapshot.availableBytes))
                        .font(.headline)
                        .foregroundStyle(.green)
                }
            }
        }
        .padding(20)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func statCard(title: String, value: String, subtitle: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            Text(value)
                .font(.title3.bold())
            Text(title)
                .font(.subheadline.weight(.medium))
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

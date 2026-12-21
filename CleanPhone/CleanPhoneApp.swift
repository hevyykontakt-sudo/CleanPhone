import SwiftUI

@main
struct CleanPhoneApp: App {
    @StateObject private var storageService = DeviceStorageService()
    @StateObject private var photoService = PhotoCleanerService()
    @StateObject private var contactsService = ContactsCleanerService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(storageService)
                .environmentObject(photoService)
                .environmentObject(contactsService)
        }
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Pulpit", systemImage: "gauge.with.dots.needle.33percent")
                }

            PhotosCleanerView()
                .tabItem {
                    Label("Zdjęcia", systemImage: "photo.on.rectangle.angled")
                }

            ContactsCleanerView()
                .tabItem {
                    Label("Kontakty", systemImage: "person.2.crop.square.stack")
                }

            TipsView()
                .tabItem {
                    Label("Optymalizacja", systemImage: "sparkles")
                }
        }
    }
}

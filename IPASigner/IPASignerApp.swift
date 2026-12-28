import SwiftUI

@main
struct IPASignerApp: App {
    @StateObject private var library = AppLibraryStore()
    @StateObject private var certificates = CertificateStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(library)
                .environmentObject(certificates)
                // No forced color scheme: follow the iPhone's current appearance.
        }
    }
}

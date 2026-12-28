import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            AppsView()
                .tabItem { Label("应用库", systemImage: "square.grid.2x2") }
            CertificatesView()
                .tabItem { Label("证书", systemImage: "checkmark.seal") }
            AboutView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
        .tint(.cyan)
    }
}

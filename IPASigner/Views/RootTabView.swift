import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            AppsView()
                .tabItem { Label("应用库", systemImage: "square.grid.2x2") }
            FilesView()
                .tabItem { Label("文件管理", systemImage: "folder") }
            CertificatesView()
                .tabItem { Label("证书", systemImage: "checkmark.seal") }
            NavigationStack {
                DeviceInfoView()
            }
            .tabItem { Label("设备 UDID", systemImage: "iphone.gen3") }
            AboutView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
        .tint(.cyan)
    }
}

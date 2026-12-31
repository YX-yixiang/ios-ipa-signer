import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            SoftwareSourcesView()
                .tabItem { Label("软件源", systemImage: "shippingbox") }
            AppsView()
                .tabItem { Label("应用库", systemImage: "app") }
            FilesView()
                .tabItem { Label("文件", systemImage: "folder") }
            CertificatesView()
                .tabItem { Label("证书", systemImage: "checkmark.seal") }
            NavigationStack {
                DeviceInfoView()
            }
            .tabItem { Label("设备", systemImage: "iphone.gen3") }
        }
        .tint(.orange)
    }
}

import SwiftUI

struct AppDetailView: View {
    let app: IPARecord
    @EnvironmentObject private var library: AppLibraryStore
    @EnvironmentObject private var certificates: CertificateStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingSigner = false
    @State private var showingPackageMode = false

    var body: some View {
        NavigationStack {
            List {
                Section("基本信息") {
                    LabeledContent("应用名称", value: app.displayName)
                    LabeledContent("Bundle ID", value: app.bundleIdentifier)
                    LabeledContent("版本", value: app.version)
                    LabeledContent("Build", value: app.build)
                    LabeledContent("文件大小", value: app.sizeDescription)
                    LabeledContent("导入文件", value: app.fileName)
                }
                Section("详细参数") {
                    LabeledContent("可执行文件", value: app.executable ?? "未读取")
                    LabeledContent("最低系统版本", value: app.minimumOSVersion ?? "未读取")
                    LabeledContent("平台", value: app.platform ?? "未读取")
                    LabeledContent("设备支持", value: app.deviceFamilies ?? "未读取")
                    LabeledContent("包类型", value: app.packageType ?? "未读取")
                    LabeledContent("导入时间", value: app.importedAt.formatted(date: .abbreviated, time: .shortened))
                }
                Section {
                    Button { showingSigner = true } label: { Label("签名模式", systemImage: "signature") }
                        .disabled(certificates.certificates.isEmpty)
                    Button { showingPackageMode = true } label: { Label("制作包模式", systemImage: "shippingbox") }
                } header: {
                    Text("操作")
                } footer: {
                    if certificates.certificates.isEmpty {
                        Text("尚未导入签名证书。签名模式需要先在“证书”页面导入 P12 和匹配的描述文件；制作包模式不需要证书。")
                    }
                }
            }
            .navigationTitle(app.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("关闭") { dismiss() } } }
            .sheet(isPresented: $showingSigner) {
                SigningView(app: app, ipaURL: library.fileURL(for: app))
                    .environmentObject(certificates)
            }
            .sheet(isPresented: $showingPackageMode) {
                PackageModeView()
                    .environmentObject(library)
            }
        }
    }
}

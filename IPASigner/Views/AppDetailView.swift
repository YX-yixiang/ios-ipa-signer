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
                Section("应用操作") {
                    Button { showingSigner = true } label: {
                        Label("签名此应用", systemImage: "signature")
                    }
                    Button { showingPackageMode = true } label: {
                        Label("修改参数 / 制作 IPA", systemImage: "slider.horizontal.3")
                    }
                } footer: {
                    Text(certificates.certificates.isEmpty
                         ? "签名需要先导入 P12 和匹配的描述文件。修改参数可以先生成新的未签名 IPA。"
                         : "可以直接选择证书签名，也可以先修改应用名称、Bundle ID、版本和 Build 后生成新的未签名 IPA。")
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
                NavigationStack {
                    PackageModeView(app: app)
                        .environmentObject(library)
                }
            }
        }
    }
}

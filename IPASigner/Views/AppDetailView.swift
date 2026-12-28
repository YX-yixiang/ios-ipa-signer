import SwiftUI

struct AppDetailView: View {
    let app: IPARecord
    @EnvironmentObject private var library: AppLibraryStore
    @EnvironmentObject private var certificates: CertificateStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingSigner = false

    var body: some View {
        NavigationStack {
            List {
                Section("应用信息") {
                    LabeledContent("名称", value: app.displayName)
                    LabeledContent("Bundle ID", value: app.bundleIdentifier)
                    LabeledContent("版本", value: app.version)
                    LabeledContent("Build", value: app.build)
                    LabeledContent("文件大小", value: app.sizeDescription)
                    LabeledContent("文件", value: app.fileName)
                }
                Section {
                    Button {
                        showingSigner = true
                    } label: {
                        Label("使用证书重签名", systemImage: "signature")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .disabled(certificates.certificates.isEmpty)
                } footer: {
                    if certificates.certificates.isEmpty {
                        Text("请先在“证书”页面导入匹配的 P12 和 MobileProvision。")
                    }
                }
            }
            .navigationTitle(app.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("关闭") { dismiss() } } }
            .sheet(isPresented: $showingSigner) {
                SigningView(app: app, ipaURL: library.fileURL(for: app))
            }
        }
    }
}

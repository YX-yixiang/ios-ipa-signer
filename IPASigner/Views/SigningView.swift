import SwiftUI

struct SigningView: View {
    let app: IPARecord
    let ipaURL: URL
    @EnvironmentObject private var store: CertificateStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var selectedCertificateID: UUID?
    @State private var isSigning = false
    @State private var outputURL: URL?
    @State private var resultMessage: String?
    @State private var errorMessage: String?
    @State private var manifestURLText = ""
    @State private var showingCertificateImport = false

    private var selectedCertificate: CertificateRecord? {
        store.certificates.first { $0.id == selectedCertificateID } ?? store.certificates.first
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("待签名应用") {
                    LabeledContent("应用", value: app.displayName)
                    LabeledContent("Bundle ID", value: app.bundleIdentifier)
                    LabeledContent("版本", value: "\(app.version) (\(app.build))")
                }
                Section("签名证书") {
                    if store.certificates.isEmpty {
                        Text("尚未导入签名证书。")
                            .foregroundStyle(.secondary)
                        Button {
                            showingCertificateImport = true
                        } label: {
                            Label("导入 P12 和描述文件", systemImage: "plus")
                        }
                    } else {
                        Picker("证书", selection: $selectedCertificateID) {
                            ForEach(store.certificates) { certificate in
                                Text("\(certificate.displayName) · \(certificate.teamIdentifier)")
                                    .tag(Optional(certificate.id))
                            }
                        }
                        if let certificate = selectedCertificate {
                            LabeledContent("描述文件授权", value: certificate.applicationIdentifier)
                            LabeledContent("有效期至", value: certificate.expirationDescription)
                        }
                    }
                }
                Section {
                    Button {
                        startSigning()
                    } label: {
                        HStack {
                            Spacer()
                            if isSigning { ProgressView("正在签名…") }
                            else { Label("开始重签名", systemImage: "signature") }
                            Spacer()
                        }
                    }
                    .disabled(isSigning || selectedCertificate == nil)
                } footer: {
                    Text("签名在 iPhone 本机完成。原始 IPA 不会被覆盖，签名结果会另存为新文件。若修改过 Bundle ID，所选描述文件必须授权新的 Bundle ID。")
                }
                if let resultMessage {
                    Section("签名结果") {
                        Text(resultMessage).font(.footnote)
                        if let outputURL {
                            ShareLink(item: outputURL) {
                                Label("导出签名后的 IPA", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    Section {
                        TextField("HTTPS manifest.plist 地址", text: $manifestURLText)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                            .autocorrectionDisabled()
                        Button {
                            openSystemInstaller()
                        } label: {
                            Label("调用 iOS 系统安装", systemImage: "arrow.down.app")
                                .frame(maxWidth: .infinity)
                        }
                        .disabled(!isValidManifestURL)
                    } header: {
                        Text("系统安装")
                    } footer: {
                        Text("需要先把签名后的 IPA 和安装 manifest 托管到支持 HTTPS 的网站，再填写 manifest.plist 地址。iOS 会接管后续安装。")
                    }
                }
            }
            .navigationTitle("IPA 重签名")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("关闭") { dismiss() } } }
            .onAppear { selectedCertificateID = selectedCertificate?.id }
            .sheet(isPresented: $showingCertificateImport) {
                CertificateImportView().environmentObject(store)
            }
            .alert("签名失败", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("好", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
    }

    private var isValidManifestURL: Bool {
        guard let url = URL(string: manifestURLText.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https", url.host != nil else { return false }
        return true
    }

    private func openSystemInstaller() {
        guard isValidManifestURL else {
            errorMessage = "请输入有效的 HTTPS manifest.plist 地址。"
            return
        }
        var components = URLComponents()
        components.scheme = "itms-services"
        components.queryItems = [
            URLQueryItem(name: "action", value: "download-manifest"),
            URLQueryItem(name: "url", value: manifestURLText.trimmingCharacters(in: .whitespacesAndNewlines))
        ]
        guard let installURL = components.url else {
            errorMessage = "无法生成系统安装地址。"
            return
        }
        openURL(installURL)
    }

    private func startSigning() {
        guard let certificate = selectedCertificate,
              let password = store.password(for: certificate) else {
            errorMessage = "证书密码不可用，请重新导入证书。"
            return
        }
        do {
            let p12 = try Data(contentsOf: store.p12URL(for: certificate))
            let profile = try Data(contentsOf: store.profileURL(for: certificate))
            isSigning = true
            resultMessage = nil
            Task {
                do {
                    let result = try await Task.detached(priority: .userInitiated) {
                        try SigningService.sign(
                            ipaURL: ipaURL, bundleIdentifier: app.bundleIdentifier, certificate: certificate,
                            p12Data: p12, profileData: profile, password: password
                        )
                    }.value
                    outputURL = result.outputURL
                    resultMessage = "签名完成。已处理 \(result.signedCodeCount) 个 Mach-O 文件，生成 \(result.sealedBundleCount) 个资源签名封印。"
                } catch {
                    errorMessage = error.localizedDescription
                }
                isSigning = false
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

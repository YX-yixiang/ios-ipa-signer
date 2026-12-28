import SwiftUI

struct SigningView: View {
    let app: IPARecord
    let ipaURL: URL
    @EnvironmentObject private var store: CertificateStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedCertificateID: UUID?
    @State private var isSigning = false
    @State private var outputURL: URL?
    @State private var resultMessage: String?
    @State private var errorMessage: String?

    private var selectedCertificate: CertificateRecord? {
        store.certificates.first { $0.id == selectedCertificateID } ?? store.certificates.first
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("待签名应用") {
                    LabeledContent("应用", value: app.displayName)
                    LabeledContent("Bundle ID", value: app.bundleIdentifier)
                }
                Section("签名证书") {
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
                    Text("签名在 iPhone 本机完成。原始 IPA 不会被覆盖，签名结果会另存为新文件。")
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
                }
            }
            .navigationTitle("IPA 重签名")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("关闭") { dismiss() } } }
            .onAppear { selectedCertificateID = selectedCertificate?.id }
            .alert("签名失败", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("好", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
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
                            ipaURL: ipaURL,
                            certificate: certificate,
                            p12Data: p12,
                            profileData: profile,
                            password: password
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

import SwiftUI
import UniformTypeIdentifiers

struct CertificateImportView: View {
    @EnvironmentObject private var store: CertificateStore
    @Environment(\.dismiss) private var dismiss
    @State private var p12URL: URL?
    @State private var profileURL: URL?
    @State private var password = ""
    @State private var importingP12 = false
    @State private var importingProfile = false
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("签名证书") {
                    Button { importingP12 = true } label: {
                        fileRow(title: "选择 P12 证书", file: p12URL)
                    }
                    SecureField("P12 密码", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section("描述文件") {
                    Button { importingProfile = true } label: {
                        fileRow(title: "选择 MobileProvision", file: profileURL)
                    }
                }
                Section {
                    Button {
                        saveCertificate()
                    } label: {
                        HStack {
                            Spacer()
                            if isSaving { ProgressView() } else { Text("验证并保存证书") }
                            Spacer()
                        }
                    }
                    .disabled(p12URL == nil || profileURL == nil || isSaving)
                } footer: {
                    Text("保存前会检查 P12 密码、私钥与描述文件中的开发者证书是否匹配，以及描述文件是否过期。密码保存在 iOS 钥匙串中。")
                }
            }
            .navigationTitle("添加证书")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("取消") { dismiss() } } }
            .fileImporter(isPresented: $importingP12, allowedContentTypes: [UTType(filenameExtension: "p12") ?? .data]) { result in
                switch result { case .success(let url): p12URL = url; case .failure(let error): errorMessage = error.localizedDescription }
            }
            .fileImporter(isPresented: $importingProfile, allowedContentTypes: [UTType(filenameExtension: "mobileprovision") ?? .data]) { result in
                switch result { case .success(let url): profileURL = url; case .failure(let error): errorMessage = error.localizedDescription }
            }
            .alert("证书导入失败", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("好", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
    }

    @ViewBuilder private func fileRow(title: String, file: URL?) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).foregroundStyle(.primary)
                Text(file?.lastPathComponent ?? "尚未选择")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Image(systemName: file == nil ? "doc.badge.plus" : "checkmark.circle.fill")
                .foregroundStyle(file == nil ? .secondary : .green)
        }
    }

    private func saveCertificate() {
        guard let p12URL, let profileURL else { return }
        isSaving = true
        do {
            try store.add(p12URL: p12URL, profileURL: profileURL, password: password)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
        isSaving = false
    }
}

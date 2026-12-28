import SwiftUI

struct CertificateImportView: View {
    @EnvironmentObject private var store: CertificateStore
    @Environment(\.dismiss) private var dismiss
    @State private var p12URL: URL?
    @State private var profileURL: URL?
    @State private var choosingP12 = false
    @State private var choosingProfile = false
    @State private var password = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("签名证书") {
                    Button { choosingP12 = true } label: {
                        fileRow(title: "选择 P12 证书", file: p12URL)
                    }
                    .sheet(isPresented: $choosingP12) {
                        DocumentPicker(allowsMultipleSelection: false) { urls in
                            p12URL = urls.first
                            if let url = p12URL, url.pathExtension.lowercased() != "p12" {
                                errorMessage = "请选择 .p12 证书文件。"
                                p12URL = nil
                            }
                        }
                    }
                    SecureField("P12 密码", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section("描述文件") {
                    Button { choosingProfile = true } label: {
                        fileRow(title: "选择 MobileProvision", file: profileURL)
                    }
                    .sheet(isPresented: $choosingProfile) {
                        DocumentPicker(allowsMultipleSelection: false) { urls in
                            profileURL = urls.first
                            if let url = profileURL, url.pathExtension.lowercased() != "mobileprovision" {
                                errorMessage = "请选择 .mobileprovision 描述文件。"
                                profileURL = nil
                            }
                        }
                    }
                }
                Section {
                    Button { saveCertificate() } label: {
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
                .foregroundColor(file == nil ? .secondary : .green)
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

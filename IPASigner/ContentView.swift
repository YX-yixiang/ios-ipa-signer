import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var certificates = CertificateStore()
    @StateObject private var profiles = ProvisioningStore()

    @State private var showingIPAImporter = false
    @State private var showingP12Importer = false
    @State private var showingProfileImporter = false
    @State private var showingPasswordPrompt = false
    @State private var p12Password = ""
    @State private var selectedP12URL: URL?
    @State private var ipaInfo: IPAInfo?
    @State private var isInspecting = false
    @State private var message: String?
    @State private var errorMessage: String?

    private let inspector = IPAInspector()
    private let capability = StandardIOSCapabilityDetector().report()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header
                    capabilityCard
                    ipaCard
                    certificateCard
                    profileCard
                    footer
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("IPA Signer")
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $showingIPAImporter, allowedContentTypes: [UTType(filenameExtension: "ipa") ?? .data]) { result in
                handleIPA(result)
            }
            .fileImporter(isPresented: $showingP12Importer, allowedContentTypes: [.data]) { result in
                switch result {
                case .success(let url):
                    selectedP12URL = url
                    showingPasswordPrompt = true
                case .failure(let error): errorMessage = error.localizedDescription
                }
            }
            .fileImporter(isPresented: $showingProfileImporter, allowedContentTypes: [.data]) { result in
                do {
                    let url = try result.get()
                    try profiles.importProfile(from: url)
                    message = "描述文件已导入。"
                } catch { errorMessage = error.localizedDescription }
            }
            .alert("输入 P12 密码", isPresented: $showingPasswordPrompt) {
                SecureField("证书密码", text: $p12Password)
                Button("导入") { importP12() }
                Button("取消", role: .cancel) { selectedP12URL = nil; p12Password = "" }
            } message: {
                Text("密码仅用于本次导入，不会保存到普通配置文件。")
            }
            .alert("提示", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("好", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
            .alert("发生错误", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("好", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "signature")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.tint)
                VStack(alignment: .leading) {
                    Text("iOS IPA Signer").font(.title2.bold())
                    Text("本地 IPA 分析 · 证书 · 描述文件").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("v0.1").font(.caption.monospaced()).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    private var capabilityCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("当前设备能力", systemImage: "iphone.gen3")
                .font(.headline)
            HStack {
                Text(capability.environment.rawValue)
                Spacer()
                Text("标准模式").font(.caption.bold()).padding(.horizontal, 9).padding(.vertical, 5)
                    .background(.orange.opacity(0.15), in: Capsule())
            }
            Text(capability.explanation)
                .font(.footnote).foregroundStyle(.secondary)
            Text("增强环境检测与安装适配器尚未接入；不会假报签名成功。")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    private var ipaCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("IPA 文件", systemImage: "doc.zipper").font(.headline)
            Button { showingIPAImporter = true } label: {
                Label("选择 IPA 文件", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            if isInspecting { ProgressView("正在分析 IPA…") }
            if let info = ipaInfo {
                Divider()
                infoRow("应用名称", info.appName)
                infoRow("Bundle ID", info.bundleIdentifier)
                infoRow("版本", "\(info.version) (\(info.build))")
                infoRow("最低系统", info.minimumOS)
                infoRow("文件", info.fileName)
                Text("IPA 元数据读取成功。此结果不代表签名有效或可安装。")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("选择 IPA 后，将读取 Payload 中的应用信息。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    private var certificateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("签名证书", systemImage: "key.horizontal").font(.headline)
            Button { showingP12Importer = true } label: {
                Label("导入 P12 证书", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            if let cert = certificates.summary {
                infoRow("证书名称", cert.commonName)
                infoRow("来源文件", cert.fileName)
                infoRow("有效期至", cert.expiry?.formatted(date: .abbreviated, time: .omitted) ?? "未读取")
                Text(cert.fingerprintNote).font(.caption).foregroundStyle(.secondary)
            } else {
                Text("尚未导入证书。").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("描述文件", systemImage: "doc.badge.gearshape").font(.headline)
            Button { showingProfileImporter = true } label: {
                Label("导入 MobileProvision", systemImage: "plus.circle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            if let profile = profiles.summary {
                infoRow("文件", profile.fileName)
                infoRow("导入时间", profile.importedAt.formatted(date: .abbreviated, time: .shortened))
                Text(profile.note).font(.caption).foregroundStyle(.secondary)
            } else {
                Text("尚未导入描述文件。").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button {
                errorMessage = "v0.1 先完成文件、证书和描述文件检查。完整本地重签名及安装需要兼容的增强运行环境适配器，当前不会伪装成已完成。"
            } label: {
                Label("检查签名条件", systemImage: "checkmark.shield")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(ipaInfo == nil)
            Text("IPA Signer 是本地文件工具原型。请仅处理你有权修改和分发的应用。")
                .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(.top, 4)
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value).multilineTextAlignment(.trailing).textSelection(.enabled)
        }
        .font(.footnote)
    }

    private func handleIPA(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            isInspecting = true
            Task {
                defer { isInspecting = false }
                do { ipaInfo = try inspector.inspect(url) }
                catch { errorMessage = error.localizedDescription }
            }
        } catch { errorMessage = error.localizedDescription }
    }

    private func importP12() {
        guard let url = selectedP12URL else { return }
        do {
            try certificates.importP12(from: url, password: p12Password)
            message = "P12 身份导入成功。"
        } catch { errorMessage = error.localizedDescription }
        selectedP12URL = nil
        p12Password = ""
    }
}

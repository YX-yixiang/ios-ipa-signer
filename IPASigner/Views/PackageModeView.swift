import SwiftUI

struct PackageModeView: View {
    @EnvironmentObject private var library: AppLibraryStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedAppID: UUID?
    @State private var displayName = ""
    @State private var bundleIdentifier = ""
    @State private var version = ""
    @State private var build = ""
    @State private var isPackaging = false
    @State private var outputURL: URL?
    @State private var errorMessage: String?

    init(app: IPARecord? = nil) {
        _selectedAppID = State(initialValue: app?.id)
        _displayName = State(initialValue: app?.displayName ?? "")
        _bundleIdentifier = State(initialValue: app?.bundleIdentifier ?? "")
        _version = State(initialValue: app?.version ?? "")
        _build = State(initialValue: app?.build ?? "")
    }

    private var selectedApp: IPARecord? { library.apps.first { $0.id == selectedAppID } }

    var body: some View {
        Form {
            Section("选择 IPA") {
                if library.apps.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "shippingbox").font(.largeTitle).foregroundStyle(.secondary)
                        Text("应用库为空").font(.headline)
                        Text("请先在应用库导入一个 IPA 文件。").font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 18)
                } else {
                    Picker("源应用", selection: $selectedAppID) {
                        Text("请选择").tag(Optional<UUID>.none)
                        ForEach(library.apps) { app in
                            Text("\(app.displayName) · \(app.version)").tag(Optional(app.id))
                        }
                    }
                    if let selectedApp {
                        LabeledContent("原始 Bundle ID", value: selectedApp.bundleIdentifier)
                        LabeledContent("原始文件", value: selectedApp.fileName)
                    }
                }
            }
            Section("应用参数") {
                TextField("桌面显示名称", text: $displayName)
                TextField("Bundle ID", text: $bundleIdentifier)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .keyboardType(.URL)
                TextField("版本号", text: $version)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("Build", text: $build)
                    .keyboardType(.numbersAndPunctuation)
                Text("会同步修改主应用及以主 Bundle ID 为前缀的扩展 Bundle ID，并移除旧签名和旧描述文件。修改 Bundle ID 后，必须使用授权该新 ID 的描述文件重新签名。")
                    .font(.footnote).foregroundStyle(.secondary)
                Button {
                    startPackaging()
                } label: {
                    HStack {
                        Spacer()
                        if isPackaging { ProgressView("正在修改并打包…") }
                        else { Label("生成新的未签名 IPA", systemImage: "shippingbox") }
                        Spacer()
                    }
                }
                .disabled(isPackaging || selectedApp == nil ||
                          displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          version.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          build.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if let outputURL {
                Section("打包结果") {
                    Label(outputURL.lastPathComponent, systemImage: "checkmark.circle.fill").font(.footnote)
                    ShareLink(item: outputURL) {
                        Label("导出新 IPA", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                    }
                    Button("完成并返回应用库") { dismiss() }
                }
            }
            Section {
                Label("修改应用参数会使原有签名失效。生成的 IPA 是未签名包，必须再使用匹配证书重签名才能安装。", systemImage: "info.circle")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("修改参数 / 制作包")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selectedAppID) { newValue in
            guard let app = library.apps.first(where: { $0.id == newValue }) else { return }
            displayName = app.displayName
            bundleIdentifier = app.bundleIdentifier
            version = app.version
            build = app.build
            outputURL = nil
        }
        .onAppear {
            if selectedAppID == nil, let first = library.apps.first {
                selectedAppID = first.id
                displayName = first.displayName
                bundleIdentifier = first.bundleIdentifier
                version = first.version
                build = first.build
            }
        }
        .alert("打包失败", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("好", role: .cancel) { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
    }

    private func startPackaging() {
        guard let app = selectedApp else { return }
        let sourceURL = library.fileURL(for: app)
        let options = IPAPackageOptions(
            displayName: displayName,
            bundleIdentifier: bundleIdentifier,
            version: version,
            build: build
        )
        isPackaging = true
        outputURL = nil
        Task {
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try IPAPackagingService.package(ipaURL: sourceURL, options: options)
                }.value
                outputURL = result
                _ = try library.importIPA(from: result)
            } catch {
                errorMessage = error.localizedDescription
            }
            isPackaging = false
        }
    }
}

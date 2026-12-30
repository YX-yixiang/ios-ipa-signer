import SwiftUI

struct PackageModeView: View {
    @EnvironmentObject private var library: AppLibraryStore
    @State private var selectedAppID: UUID?
    @State private var displayName = ""
    @State private var isPackaging = false
    @State private var outputURL: URL?
    @State private var errorMessage: String?

    private var selectedApp: IPARecord? {
        library.apps.first { $0.id == selectedAppID }
    }

    var body: some View {
        Form {
            Section("选择 IPA") {
                if library.apps.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "shippingbox").font(.largeTitle).foregroundStyle(.secondary)
                        Text("应用库为空").font(.headline)
                        Text("请先在应用库导入一个 IPA 文件。")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                } else {
                    Picker("源应用", selection: $selectedAppID) {
                        Text("请选择").tag(Optional<UUID>.none)
                        ForEach(library.apps) { app in
                            Text("\(app.displayName) · \(app.version)")
                                .tag(Optional(app.id))
                        }
                    }
                    if let selectedApp {
                        LabeledContent("Bundle ID", value: selectedApp.bundleIdentifier)
                        LabeledContent("原始文件", value: selectedApp.fileName)
                    }
                }
            }

            Section("打包设置") {
                TextField("新的桌面显示名称", text: $displayName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Text("当前版本先提供安全的基础改名打包：只修改 CFBundleDisplayName，不改 Bundle ID、权限或程序代码。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button {
                    startPackaging()
                } label: {
                    HStack {
                        Spacer()
                        if isPackaging { ProgressView("正在解包并重新打包…") }
                        else { Label("生成未签名 IPA", systemImage: "shippingbox") }
                        Spacer()
                    }
                }
                .disabled(isPackaging || selectedApp == nil || displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if let outputURL {
                Section("打包结果") {
                    Label(outputURL.lastPathComponent, systemImage: "checkmark.circle.fill")
                        .font(.footnote)
                    ShareLink(item: outputURL) {
                        Label("导出新 IPA", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                }
            }

            Section {
                Label("打包后的 IPA 会使原有签名失效，必须再选择匹配证书进行重签名，才能安装。", systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("做包模式")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selectedAppID) { newValue in
            if let app = library.apps.first(where: { $0.id == newValue }) {
                displayName = app.displayName
                outputURL = nil
            }
        }
        .onAppear {
            if selectedAppID == nil, let first = library.apps.first {
                selectedAppID = first.id
                displayName = first.displayName
            }
        }
        .alert("打包失败", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("好", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func startPackaging() {
        guard let app = selectedApp else { return }
        let sourceURL = library.fileURL(for: app)
        let requestedName = displayName
        isPackaging = true
        outputURL = nil
        Task {
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try IPAPackagingService.package(ipaURL: sourceURL, displayName: requestedName)
                }.value
                outputURL = result
            } catch {
                errorMessage = error.localizedDescription
            }
            isPackaging = false
        }
    }
}

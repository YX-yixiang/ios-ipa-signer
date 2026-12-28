import SwiftUI

struct AppsView: View {
    @EnvironmentObject private var library: AppLibraryStore
    @State private var showingPicker = false
    @State private var selectedApp: IPARecord?
    @State private var isImporting = false
    @State private var alertTitle = "操作失败"
    @State private var alertMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if library.apps.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "shippingbox")
                            .font(.system(size: 46))
                            .foregroundStyle(.secondary)
                        Text("还没有 IPA").font(.title3.weight(.semibold))
                        Text("选择 IPA 文件后，点击右上角“选取”完成导入。导入成功后会复制到本机应用库。")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("选择 IPA 文件") { showingPicker = true }
                            .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
                } else {
                    List {
                        ForEach(library.apps) { app in
                            Button { selectedApp = app } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "app.dashed")
                                        .font(.system(size: 30))
                                        .foregroundStyle(.tint)
                                        .frame(width: 48, height: 48)
                                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(app.displayName).font(.headline).foregroundStyle(.primary)
                                        Text(app.bundleIdentifier).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                        Text("版本 \(app.version) (\(app.build)) · \(app.sizeDescription)")
                                            .font(.caption2).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 4)
                            }
                            .swipeActions {
                                Button(role: .destructive) { library.remove(app) } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("IPA 签名工具")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingPicker = true } label: {
                        if isImporting { ProgressView() } else { Image(systemName: "plus") }
                    }
                    .disabled(isImporting)
                    .accessibilityLabel("导入 IPA")
                }
            }
            .sheet(isPresented: $showingPicker) {
                DocumentPicker(allowsMultipleSelection: true) { urls in
                    importFiles(urls)
                }
            }
            .sheet(item: $selectedApp) { app in
                AppDetailView(app: app)
            }
            .alert(alertTitle, isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button("好", role: .cancel) { alertMessage = nil }
            } message: { Text(alertMessage ?? "") }
        }
    }

    private func importFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        isImporting = true
        var imported = 0
        var failures: [String] = []
        for url in urls {
            guard url.pathExtension.lowercased() == "ipa" else {
                failures.append("\(url.lastPathComponent)：不是 IPA 文件")
                continue
            }
            do {
                try library.importIPA(from: url)
                imported += 1
            } catch {
                failures.append("\(url.lastPathComponent)：\(error.localizedDescription)")
            }
        }
        isImporting = false
        if failures.isEmpty {
            alertTitle = "导入成功"
            alertMessage = "已成功导入 \(imported) 个 IPA，文件已复制到本机应用库。"
        } else {
            alertTitle = imported > 0 ? "部分导入成功" : "导入失败"
            alertMessage = (imported > 0 ? "成功导入 \(imported) 个文件。\n" : "") + failures.joined(separator: "\n")
        }
    }
}

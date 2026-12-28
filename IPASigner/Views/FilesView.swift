import SwiftUI

private struct StoredFileItem: Identifiable {
    let url: URL
    let size: Int64
    let modified: Date?
    var id: String { url.absoluteString }
}

private struct StoredFolder: Identifiable {
    let name: String
    let detail: String
    let url: URL
    var id: String { name }
}

struct FilesView: View {
    @State private var folders: [StoredFolder] = []
    @State private var contents: [String: [StoredFileItem]] = [:]

    private var definitions: [StoredFolder] {
        [
            StoredFolder(name: "IPA 原始文件", detail: "导入的 IPA 包", url: AppPaths.library),
            StoredFolder(name: "P12 证书", detail: "本机保存的签名证书", url: AppPaths.certificates),
            StoredFolder(name: "描述文件", detail: "MobileProvision 文件", url: AppPaths.profiles),
            StoredFolder(name: "签名输出", detail: "重签名后导出的 IPA", url: AppPaths.signed)
        ]
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(folders) { folder in
                        DisclosureGroup {
                            let items = contents[folder.id] ?? []
                            if items.isEmpty {
                                Label("文件夹为空", systemImage: "folder").foregroundStyle(.secondary).padding(.vertical, 8)
                                    .listRowSeparator(.hidden)
                            } else {
                                ForEach(items) { item in
                                    HStack(spacing: 10) {
                                        Image(systemName: iconName(for: item.url))
                                            .foregroundStyle(.secondary)
                                            .frame(width: 25)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(item.url.lastPathComponent)
                                                .font(.subheadline)
                                                .lineLimit(1)
                                            Text(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
                                                .font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        ShareLink(item: item.url) {
                                            Image(systemName: "square.and.arrow.up")
                                        }
                                        .accessibilityLabel("分享或导出文件")
                                    }
                                    .padding(.vertical, 3)
                                }
                            }
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(folder.name).font(.headline)
                                    Text("\(folder.detail) · \((contents[folder.id] ?? []).count) 个文件")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: "folder.fill").foregroundStyle(.tint)
                            }
                        }
                    }
                } footer: {
                    Text("文件保存在本机 App 沙盒中。P12 证书属于敏感文件，分享前请确认接收方可信。")
                }
            }
            .navigationTitle("文件管理")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { reload() } label: { Image(systemName: "arrow.clockwise") }
                        .accessibilityLabel("刷新文件列表")
                }
            }
            .onAppear { reload() }
            .refreshable { reload() }
        }
    }

    private func reload() {
        folders = definitions
        var updated: [String: [StoredFileItem]] = [:]
        for folder in definitions {
            let urls = (try? FileManager.default.contentsOfDirectory(
                at: folder.url,
                includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            )) ?? []
            updated[folder.id] = urls.map { url in
                let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                return StoredFileItem(url: url, size: Int64(values?.fileSize ?? 0), modified: values?.contentModificationDate)
            }.sorted { $0.url.lastPathComponent.localizedCaseInsensitiveCompare($1.url.lastPathComponent) == .orderedAscending }
        }
        contents = updated
    }

    private func iconName(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "ipa": return "app"
        case "p12": return "lock.doc"
        case "mobileprovision": return "doc.badge.gearshape"
        default: return "doc"
        }
    }
}

import SwiftUI
import UniformTypeIdentifiers

struct AppsView: View {
    @EnvironmentObject private var library: AppLibraryStore
    @State private var importing = false
    @State private var selectedApp: IPARecord?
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
                        Text("导入一个 IPA 文件，查看应用信息并开始重签名。")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("导入 IPA") { importing = true }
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
                                        .foregroundStyle(.cyan)
                                        .frame(width: 48, height: 48)
                                        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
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
                    Button { importing = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("导入 IPA")
                }
            }
            .fileImporter(
                isPresented: $importing,
                allowedContentTypes: [UTType(filenameExtension: "ipa") ?? .data],
                allowsMultipleSelection: true
            ) { result in
                do {
                    for url in try result.get() { try library.importIPA(from: url) }
                } catch { alertMessage = error.localizedDescription }
            }
            .sheet(item: $selectedApp) { app in
                AppDetailView(app: app)
            }
            .alert("操作失败", isPresented: Binding(get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } })) {
                Button("好", role: .cancel) { alertMessage = nil }
            } message: { Text(alertMessage ?? "") }
        }
    }
}

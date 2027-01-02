import SwiftUI

struct SoftwareSourcesView: View {
    @StateObject private var store = SoftwareSourceStore()
    @EnvironmentObject private var library: AppLibraryStore
    @State private var showingAdd = false
    @State private var sourceName = ""
    @State private var sourceURL = ""
    @State private var downloading: Set<String> = []
    @State private var notice: String?

    var body: some View {
        NavigationStack {
            List {
                sourceContent
            }
            .navigationTitle("软件源")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink { AppsView() } label: { Image(systemName: "app") }
                        .accessibilityLabel("应用库")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("添加软件源")
                }
            }
            .sheet(isPresented: $showingAdd) { addSourceSheet }
            .alert("提示", isPresented: alertPresented) {
                Button("好", role: .cancel) { store.errorMessage = nil; notice = nil }
            } message: {
                Text(store.errorMessage ?? notice ?? "")
            }
        }
    }

    @ViewBuilder
    private var sourceContent: some View {
        if store.sources.isEmpty {
            VStack(spacing: 14) {
                Image(systemName: "shippingbox").font(.system(size: 46)).foregroundStyle(.secondary)
                Text("还没有软件源").font(.title3.weight(.semibold))
                Text("点击右上角添加，导入兼容的 HTTPS JSON 软件源，即可浏览并下载 IPA。")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
        }
        ForEach(store.sources) { source in
            sourceSection(source)
        }
    }

    private func sourceSection(_ source: SoftwareSource) -> some View {
        Section {
            appRows(for: source)
        } header: {
            HStack {
                Text(source.name)
                Spacer()
                Button { Task { await store.refresh(source) } } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(store.loading.contains(source.id))
            }
        } footer: {
            Text(source.url.absoluteString)
        }
    }

    @ViewBuilder
    private func appRows(for source: SoftwareSource) -> some View {
        let items = store.appsBySource[source.id] ?? []
        if items.isEmpty {
            HStack {
                Text(store.loading.contains(source.id) ? "正在读取…" : "暂无应用或读取失败")
                    .foregroundStyle(.secondary)
                Spacer()
                if store.loading.contains(source.id) { ProgressView() }
                else { Button("刷新") { Task { await store.refresh(source) } } }
            }
        }
        ForEach(items) { item in
            HStack(spacing: 12) {
                AsyncSourceIcon(url: item.iconURL)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name).font(.headline)
                    Text("\(item.version) · \(item.bundleIdentifier)")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    if let description = item.description, !description.isEmpty {
                        Text(description).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                Spacer(minLength: 4)
                Button { download(item) } label: {
                    if downloading.contains(item.id) { ProgressView() }
                    else { Label("获取", systemImage: "arrow.down.circle") }
                }
                .buttonStyle(.bordered)
                .disabled(downloading.contains(item.id))
            }
            .padding(.vertical, 4)
        }
    }

    private var addSourceSheet: some View {
        NavigationStack {
            Form {
                Section("软件源信息") {
                    TextField("名称（可选）", text: $sourceName)
                    TextField("HTTPS JSON 地址", text: $sourceURL)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                }
                Section {
                    Text("格式：顶层包含 name 和 apps；每个应用包含 name、bundleIdentifier、version、downloadURL，可选 iconURL、description。IPA 下载地址必须为 HTTPS。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("导入软件源")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showingAdd = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("导入") {
                        Task {
                            await store.add(name: sourceName, urlText: sourceURL)
                            if store.errorMessage == nil {
                                showingAdd = false
                                sourceName = ""
                                sourceURL = ""
                            }
                        }
                    }
                    .disabled(sourceURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var alertPresented: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil || notice != nil },
            set: { if !$0 { store.errorMessage = nil; notice = nil } }
        )
    }

    private func download(_ item: SoftwareSourceApp) {
        downloading.insert(item.id)
        Task {
            defer { downloading.remove(item.id) }
            do {
                let (temporaryURL, response) = try await URLSession.shared.download(from: item.downloadURL)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw URLError(.badServerResponse)
                }
                try library.importIPA(from: temporaryURL)
                notice = "已下载并导入：\(item.name)。可在应用库中查看参数并进入签名/制作包流程。"
            } catch {
                notice = "下载或导入失败：\(error.localizedDescription)"
            }
        }
    }
}

private struct AsyncSourceIcon: View {
    let url: URL?
    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { Image(systemName: "app.fill").foregroundStyle(.secondary) }
                }
            } else {
                Image(systemName: "app.fill").foregroundStyle(.secondary)
            }
        }
        .frame(width: 42, height: 42)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 9))
    }
}

import Foundation
import SwiftUI

@MainActor
final class SoftwareSourceStore: ObservableObject {
    @Published private(set) var sources: [SoftwareSource] = []
    @Published private(set) var appsBySource: [UUID: [SoftwareSourceApp]] = [:]
    @Published private(set) var loading: Set<UUID> = []
    @Published var errorMessage: String?

    private let storageURL = AppPaths.root.appendingPathComponent("software-sources.json")

    init() { load() }

    func add(name: String, urlText: String) async {
        guard let url = URL(string: urlText.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https", url.host != nil else {
            errorMessage = "请输入有效的 HTTPS 软件源 JSON 地址。"
            return
        }
        guard !sources.contains(where: { $0.url == url }) else {
            errorMessage = "这个软件源已经添加。"
            return
        }
        do {
            let feed = try await fetch(url)
            let source = SoftwareSource(name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? (feed.name ?? url.host ?? "软件源") : name, url: url)
            sources.append(source)
            appsBySource[source.id] = feed.apps
            try save()
        } catch { errorMessage = "软件源导入失败：\(error.localizedDescription)" }
    }

    func refresh(_ source: SoftwareSource) async {
        loading.insert(source.id)
        defer { loading.remove(source.id) }
        do {
            let feed = try await fetch(source.url)
            appsBySource[source.id] = feed.apps
            if let index = sources.firstIndex(where: { $0.id == source.id }), let name = feed.name, !name.isEmpty {
                sources[index].name = name
                try save()
            }
        } catch { errorMessage = "读取软件源失败：\(error.localizedDescription)" }
    }

    func remove(_ source: SoftwareSource) {
        sources.removeAll { $0.id == source.id }
        appsBySource[source.id] = nil
        try? save()
    }

    private func fetch(_ url: URL) async throws -> SoftwareSourceFeed {
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(SoftwareSourceFeed.self, from: data)
    }

    private func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let saved = try? JSONDecoder().decode([SoftwareSource].self, from: data) else { return }
        sources = saved
        for source in saved {
            Task { await refresh(source) }
        }
    }

    private func save() throws {
        try JSONEncoder().encode(sources).write(to: storageURL, options: .atomic)
    }
}

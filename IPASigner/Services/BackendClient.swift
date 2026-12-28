import Foundation

struct ReleaseInfo: Decodable, Sendable {
    let published: Bool
    let version: String?
    let build: String?
    let notes: String?
    let download_url: URL?
    let minimum_version: String?
}

struct Announcement: Decodable, Identifiable, Sendable {
    let id: Int
    let title: String
    let body: String
    let created_at: String
}

private struct AnnouncementResponse: Decodable, Sendable {
    let items: [Announcement]
}

enum BackendClient {
    static let baseURL = URL(string: "https://sign.yixsc.cn")!

    static func fetchRelease() async throws -> ReleaseInfo {
        let url = baseURL.appendingPathComponent("api/v1/app/version")
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(ReleaseInfo.self, from: data)
    }

    static func fetchAnnouncements() async throws -> [Announcement] {
        let url = baseURL.appendingPathComponent("api/v1/app/announcements")
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(AnnouncementResponse.self, from: data).items
    }
}

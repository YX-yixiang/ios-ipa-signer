import Foundation

struct SoftwareSource: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var url: URL
    var addedAt: Date

    init(id: UUID = UUID(), name: String, url: URL, addedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.url = url
        self.addedAt = addedAt
    }
}

struct SoftwareSourceApp: Identifiable, Decodable, Hashable {
    var id: String { bundleIdentifier + "|" + downloadURL.absoluteString }
    let name: String
    let bundleIdentifier: String
    let version: String
    let downloadURL: URL
    let iconURL: URL?
    let description: String?

    enum CodingKeys: String, CodingKey {
        case name, bundleIdentifier, bundleId, version, downloadURL, downloadUrl, url, iconURL, iconUrl, description
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        bundleIdentifier = try c.decodeIfPresent(String.self, forKey: .bundleIdentifier)
            ?? c.decode(String.self, forKey: .bundleId)
        version = try c.decodeIfPresent(String.self, forKey: .version) ?? "未知"
        let rawURL = try c.decodeIfPresent(URL.self, forKey: .downloadURL)
            ?? c.decodeIfPresent(URL.self, forKey: .downloadUrl)
            ?? c.decode(URL.self, forKey: .url)
        guard rawURL.scheme?.lowercased() == "https" else {
            throw DecodingError.dataCorruptedError(forKey: .url, in: c, debugDescription: "软件包下载地址必须使用 HTTPS")
        }
        downloadURL = rawURL
        iconURL = try c.decodeIfPresent(URL.self, forKey: .iconURL)
            ?? c.decodeIfPresent(URL.self, forKey: .iconUrl)
        description = try c.decodeIfPresent(String.self, forKey: .description)
    }
}

struct SoftwareSourceFeed: Decodable {
    let name: String?
    let apps: [SoftwareSourceApp]
}

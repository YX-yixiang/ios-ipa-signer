import Foundation

struct IPARecord: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var fileName: String
    var storedFileName: String
    var displayName: String
    var bundleIdentifier: String
    var version: String
    var build: String
    var fileSize: Int64
    var importedAt: Date

    var sizeDescription: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
}

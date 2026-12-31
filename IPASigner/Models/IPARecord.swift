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
    var executable: String?
    var minimumOSVersion: String?
    var platform: String?
    var deviceFamilies: String?
    var packageType: String?

    var sizeDescription: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    enum CodingKeys: String, CodingKey {
        case id, fileName, storedFileName, displayName, bundleIdentifier, version, build, fileSize, importedAt
        case executable, minimumOSVersion, platform, deviceFamilies, packageType
    }

    init(id: UUID, fileName: String, storedFileName: String, displayName: String, bundleIdentifier: String,
         version: String, build: String, fileSize: Int64, importedAt: Date, executable: String? = nil,
         minimumOSVersion: String? = nil, platform: String? = nil, deviceFamilies: String? = nil, packageType: String? = nil) {
        self.id = id; self.fileName = fileName; self.storedFileName = storedFileName
        self.displayName = displayName; self.bundleIdentifier = bundleIdentifier
        self.version = version; self.build = build; self.fileSize = fileSize; self.importedAt = importedAt
        self.executable = executable; self.minimumOSVersion = minimumOSVersion; self.platform = platform
        self.deviceFamilies = deviceFamilies; self.packageType = packageType
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        fileName = try c.decode(String.self, forKey: .fileName)
        storedFileName = try c.decode(String.self, forKey: .storedFileName)
        displayName = try c.decode(String.self, forKey: .displayName)
        bundleIdentifier = try c.decode(String.self, forKey: .bundleIdentifier)
        version = try c.decode(String.self, forKey: .version)
        build = try c.decode(String.self, forKey: .build)
        fileSize = try c.decode(Int64.self, forKey: .fileSize)
        importedAt = try c.decode(Date.self, forKey: .importedAt)
        executable = try c.decodeIfPresent(String.self, forKey: .executable)
        minimumOSVersion = try c.decodeIfPresent(String.self, forKey: .minimumOSVersion)
        platform = try c.decodeIfPresent(String.self, forKey: .platform)
        deviceFamilies = try c.decodeIfPresent(String.self, forKey: .deviceFamilies)
        packageType = try c.decodeIfPresent(String.self, forKey: .packageType)
    }
}

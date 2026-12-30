import Foundation
import ZIPFoundation

enum IPAPackagingError: LocalizedError {
    case emptyDisplayName
    case missingAppBundle
    case invalidInfoPlist
    case outputMissing

    var errorDescription: String? {
        switch self {
        case .emptyDisplayName: return "请输入新的应用显示名称。"
        case .missingAppBundle: return "IPA 中没有找到 Payload/*.app。"
        case .invalidInfoPlist: return "应用 Info.plist 无法读取或写入。"
        case .outputMissing: return "打包完成后没有找到有效的 IPA 文件。"
        }
    }
}

enum IPAPackagingService {
    /// Repackages an IPA after changing only CFBundleDisplayName.
    /// This intentionally invalidates the old code signature; the output must be re-signed.
    static func package(ipaURL: URL, displayName: String) throws -> URL {
        let cleanedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedName.isEmpty else { throw IPAPackagingError.emptyDisplayName }

        let manager = FileManager.default
        let workDirectory = manager.temporaryDirectory
            .appendingPathComponent("MangoPackage-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: workDirectory) }

        let unpackedDirectory = workDirectory.appendingPathComponent("Unpacked", isDirectory: true)
        try manager.createDirectory(at: unpackedDirectory, withIntermediateDirectories: true)
        try manager.unzipItem(at: ipaURL, to: unpackedDirectory)

        let payloadDirectory = unpackedDirectory.appendingPathComponent("Payload", isDirectory: true)
        guard let appDirectory = try? manager.contentsOfDirectory(
            at: payloadDirectory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ).first(where: { $0.pathExtension.lowercased() == "app" }) else {
            throw IPAPackagingError.missingAppBundle
        }

        let infoURL = appDirectory.appendingPathComponent("Info.plist")
        guard let data = try? Data(contentsOf: infoURL),
              var plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            throw IPAPackagingError.invalidInfoPlist
        }
        plist["CFBundleDisplayName"] = cleanedName
        let updatedData = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        try updatedData.write(to: infoURL, options: .atomic)

        let safeName = cleanedName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "\\0", with: "")
        let outputURL = AppPaths.signed.appendingPathComponent(
            "\(ipaURL.deletingPathExtension().lastPathComponent)-\(safeName)-unsigned-\(Int(Date().timeIntervalSince1970)).ipa"
        )
        try manager.zipItem(
            at: unpackedDirectory,
            to: outputURL,
            shouldKeepParent: false,
            compressionMethod: .deflate
        )

        guard manager.fileExists(atPath: outputURL.path),
              (try? IPAInspector.inspect(outputURL)) != nil else {
            try? manager.removeItem(at: outputURL)
            throw IPAPackagingError.outputMissing
        }
        return outputURL
    }
}

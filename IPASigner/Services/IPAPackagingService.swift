import Foundation
import ZIPFoundation

struct IPAPackageOptions: Sendable {
    let displayName: String
    let bundleIdentifier: String
    let version: String
    let build: String
}

enum IPAPackagingError: LocalizedError {
    case emptyDisplayName
    case invalidBundleIdentifier
    case invalidVersion
    case missingAppBundle
    case invalidInfoPlist
    case outputMissing

    var errorDescription: String? {
        switch self {
        case .emptyDisplayName: return "请输入新的应用显示名称。"
        case .invalidBundleIdentifier: return "Bundle ID 格式不正确，请使用类似 com.example.app 的格式。"
        case .invalidVersion: return "版本号和 Build 不能为空。"
        case .missingAppBundle: return "IPA 中没有找到 Payload/*.app。"
        case .invalidInfoPlist: return "应用 Info.plist 无法读取或写入。"
        case .outputMissing: return "打包完成后没有找到有效的 IPA 文件。"
        }
    }
}

enum IPAPackagingService {
    /// Changes app metadata and all nested app-extension bundle identifiers.
    /// Existing signatures and embedded profiles are removed; output is unsigned.
    static func package(ipaURL: URL, options: IPAPackageOptions) throws -> URL {
        let name = options.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let bundleID = options.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        let version = options.version.trimmingCharacters(in: .whitespacesAndNewlines)
        let build = options.build.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw IPAPackagingError.emptyDisplayName }
        guard bundleID.range(of: #"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$"#, options: .regularExpression) != nil else {
            throw IPAPackagingError.invalidBundleIdentifier
        }
        guard !version.isEmpty, !build.isEmpty else { throw IPAPackagingError.invalidVersion }

        let manager = FileManager.default
        let workDirectory = manager.temporaryDirectory
            .appendingPathComponent("YixiangPackage-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: workDirectory) }

        let unpackedDirectory = workDirectory.appendingPathComponent("Unpacked", isDirectory: true)
        try manager.createDirectory(at: unpackedDirectory, withIntermediateDirectories: true)
        try manager.unzipItem(at: ipaURL, to: unpackedDirectory)

        let payloadDirectory = unpackedDirectory.appendingPathComponent("Payload", isDirectory: true)
        guard let appDirectory = try? manager.contentsOfDirectory(
            at: payloadDirectory, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]
        ).first(where: { $0.pathExtension.lowercased() == "app" }) else {
            throw IPAPackagingError.missingAppBundle
        }

        let rootInfoURL = appDirectory.appendingPathComponent("Info.plist")
        guard let rootData = try? Data(contentsOf: rootInfoURL),
              let rootPlist = try? PropertyListSerialization.propertyList(from: rootData, options: [], format: nil) as? [String: Any],
              let oldBundleID = rootPlist["CFBundleIdentifier"] as? String else {
            throw IPAPackagingError.invalidInfoPlist
        }

        let enumerator = manager.enumerator(at: payloadDirectory, includingPropertiesForKeys: [.isDirectoryKey])
        while let item = enumerator?.nextObject() as? URL {
            let path = item.path
            if item.lastPathComponent == "_CodeSignature" {
                try? manager.removeItem(at: item)
                enumerator?.skipDescendants()
                continue
            }
            if item.lastPathComponent == "embedded.mobileprovision" {
                try? manager.removeItem(at: item)
                continue
            }
            guard item.lastPathComponent == "Info.plist",
                  path.contains(".app/") else { continue }
            guard let data = try? Data(contentsOf: item),
                  var plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
                if item == rootInfoURL { throw IPAPackagingError.invalidInfoPlist }
                continue
            }
            if item == rootInfoURL {
                plist["CFBundleDisplayName"] = name
                plist["CFBundleName"] = name
                plist["CFBundleIdentifier"] = bundleID
                plist["CFBundleShortVersionString"] = version
                plist["CFBundleVersion"] = build
            } else if let nestedID = plist["CFBundleIdentifier"] as? String,
                      nestedID == oldBundleID || nestedID.hasPrefix(oldBundleID + ".") {
                plist["CFBundleIdentifier"] = bundleID + String(nestedID.dropFirst(oldBundleID.count))
            }
            let updated = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
            try updated.write(to: item, options: .atomic)
        }

        let safeName = name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "\\0", with: "")
        let outputURL = AppPaths.signed.appendingPathComponent(
            "\(ipaURL.deletingPathExtension().lastPathComponent)-\(safeName)-unsigned-\(Int(Date().timeIntervalSince1970)).ipa"
        )
        try manager.zipItem(at: unpackedDirectory, to: outputURL, shouldKeepParent: false, compressionMethod: .deflate)
        guard manager.fileExists(atPath: outputURL.path),
              let inspection = try? IPAInspector.inspect(outputURL),
              inspection.bundleIdentifier == bundleID else {
            try? manager.removeItem(at: outputURL)
            throw IPAPackagingError.outputMissing
        }
        return outputURL
    }
}

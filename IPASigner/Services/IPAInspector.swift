import Foundation
import ZIPFoundation

struct IPAInspection {
    let displayName: String
    let bundleIdentifier: String
    let version: String
    let build: String
}

enum IPAInspector {
    static func inspect(_ url: URL) throws -> IPAInspection {
        let archive: Archive
        do {
            archive = try Archive(url: url, accessMode: .read)
        } catch {
            throw IPAError.invalidArchive
        }
        guard let entry = archive.first(where: { $0.path.hasPrefix("Payload/") && $0.path.hasSuffix(".app/Info.plist") }) else {
            throw IPAError.missingApp
        }
        var plistData = Data()
        _ = try archive.extract(entry) { chunk in plistData.append(chunk) }
        guard let plist = try PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any] else {
            throw IPAError.invalidInfoPlist
        }
        let identifier = plist["CFBundleIdentifier"] as? String ?? "未知 Bundle ID"
        let name = (plist["CFBundleDisplayName"] as? String)
            ?? (plist["CFBundleName"] as? String)
            ?? entry.path.components(separatedBy: "/").last?.replacingOccurrences(of: ".app/Info.plist", with: "")
            ?? url.deletingPathExtension().lastPathComponent
        return IPAInspection(
            displayName: name,
            bundleIdentifier: identifier,
            version: plist["CFBundleShortVersionString"] as? String ?? "未知",
            build: plist["CFBundleVersion"] as? String ?? "未知"
        )
    }
}

enum IPAError: LocalizedError {
    case invalidArchive
    case missingApp
    case invalidInfoPlist
    case duplicate

    var errorDescription: String? {
        switch self {
        case .invalidArchive: return "IPA 文件无法读取，可能不是有效的 ZIP/IPA。"
        case .missingApp: return "IPA 内没有找到 Payload/*.app。"
        case .invalidInfoPlist: return "应用 Info.plist 无法解析。"
        case .duplicate: return "这个 IPA 已经导入过了。"
        }
    }
}

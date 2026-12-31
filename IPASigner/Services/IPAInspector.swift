import Foundation
import ZIPFoundation

struct IPAInspection {
    let displayName: String
    let bundleIdentifier: String
    let version: String
    let build: String
    let executable: String
    let minimumOSVersion: String
    let platform: String
    let deviceFamilies: String
    let packageType: String
}

enum IPAInspector {
    static func inspect(_ url: URL) throws -> IPAInspection {
        let archive: Archive
        do { archive = try Archive(url: url, accessMode: .read) }
        catch { throw IPAError.invalidArchive }

        let appInfoEntries = archive.filter {
            let path = $0.path
            return path.hasPrefix("Payload/") &&
                path.contains(".app/") &&
                path.hasSuffix("/Info.plist") &&
                !path.contains("/PlugIns/") &&
                !path.contains("/Watch/")
        }
        guard let entry = appInfoEntries.first else { throw IPAError.missingApp }

        var plistData = Data()
        do { _ = try archive.extract(entry) { plistData.append($0) } }
        catch { throw IPAError.invalidInfoPlist }

        guard let plist = try PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any] else {
            throw IPAError.invalidInfoPlist
        }

        let bundlePath = String(entry.path.dropLast("Info.plist".count))
        let bundleName = URL(fileURLWithPath: bundlePath).lastPathComponent
        let fallbackName = bundleName.hasSuffix(".app") ? String(bundleName.dropLast(4)) : url.deletingPathExtension().lastPathComponent
        let identifier = nonEmpty(plist["CFBundleIdentifier"] as? String) ?? "未知 Bundle ID"
        let name = nonEmpty(plist["CFBundleDisplayName"] as? String)
            ?? nonEmpty(plist["CFBundleName"] as? String)
            ?? fallbackName
        let families = (plist["UIDeviceFamily"] as? [Int] ?? []).map { family in
            switch family { case 1: return "iPhone"; case 2: return "iPad"; default: return "其他(\(family))" }
        }.joined(separator: "、")

        return IPAInspection(
            displayName: name,
            bundleIdentifier: identifier,
            version: nonEmpty(plist["CFBundleShortVersionString"] as? String) ?? "未知",
            build: nonEmpty(plist["CFBundleVersion"] as? String) ?? "未知",
            executable: nonEmpty(plist["CFBundleExecutable"] as? String) ?? "未知",
            minimumOSVersion: nonEmpty(plist["MinimumOSVersion"] as? String) ?? "未知",
            platform: (plist["DTPlatformName"] as? String) ?? "iOS",
            deviceFamilies: families.isEmpty ? "未知" : families,
            packageType: (plist["CFBundlePackageType"] as? String) ?? "APPL"
        )
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return value
    }
}

enum IPAError: LocalizedError {
    case invalidArchive
    case missingApp
    case invalidInfoPlist
    case duplicate

    var errorDescription: String? {
        switch self {
        case .invalidArchive: return "IPA 文件无法读取。请确认它是完整的 IPA 文件，而不是下载不完整或损坏的压缩包。"
        case .missingApp: return "IPA 内没有找到主应用 Payload/*.app/Info.plist。"
        case .invalidInfoPlist: return "应用 Info.plist 无法解析，文件可能损坏或格式异常。"
        case .duplicate: return "这个 IPA 已经导入过了。"
        }
    }
}

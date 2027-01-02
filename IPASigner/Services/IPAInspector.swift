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
        let identifier = clean(plist["CFBundleIdentifier"] as? String) ?? "未知 Bundle ID"
        let localizedName = localizedDisplayName(in: archive, bundleRoot: bundlePath)
        let rawName = localizedName
            ?? clean(plist["CFBundleDisplayName"] as? String)
            ?? clean(plist["CFBundleName"] as? String)
        let name = usableName(rawName) ?? usableName(clean(fallbackName)) ?? "未命名应用"
        let families = (plist["UIDeviceFamily"] as? [Int] ?? []).map { family in
            switch family { case 1: return "iPhone"; case 2: return "iPad"; default: return "其他(\(family))" }
        }.joined(separator: "、")

        return IPAInspection(
            displayName: name,
            bundleIdentifier: identifier,
            version: clean(plist["CFBundleShortVersionString"] as? String) ?? "未知",
            build: clean(plist["CFBundleVersion"] as? String) ?? "未知",
            executable: clean(plist["CFBundleExecutable"] as? String) ?? "未知",
            minimumOSVersion: clean(plist["MinimumOSVersion"] as? String) ?? "未知",
            platform: clean(plist["DTPlatformName"] as? String) ?? "iOS",
            deviceFamilies: families.isEmpty ? "未知" : families,
            packageType: clean(plist["CFBundlePackageType"] as? String) ?? "APPL"
        )
    }

    private static func localizedDisplayName(in archive: Archive, bundleRoot: String) -> String? {
        for locale in ["zh-Hans", "zh-Hant", "zh", "en"] {
            let path = bundleRoot + locale + ".lproj/InfoPlist.strings"
            guard let entry = archive.first(where: { $0.path == path }) else { continue }
            var data = Data()
            do { _ = try archive.extract(entry) { data.append($0) } }
            catch { continue }
            guard let values = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
                continue
            }
            if let name = clean(values["CFBundleDisplayName"] as? String)
                ?? clean(values["CFBundleName"] as? String) {
                return name
            }
        }
        return nil
    }

    /// Repair the common UTF-8-bytes-read-as-Latin-1 mojibake pattern without
    /// changing legitimate Chinese, Japanese, Korean, or ordinary English names.
    static func repairText(_ raw: String) -> String {
        let value = raw.precomposedStringWithCanonicalMapping
        let looksMojibake = ["Ã", "Â", "ä", "å", "æ", "ç", "è", "é"].contains { value.contains($0) }
            && !value.unicodeScalars.contains { (0x4E00...0x9FFF).contains(Int($0.value)) }
        if looksMojibake, let latinBytes = value.data(using: .windowsCP1252) ?? value.data(using: .isoLatin1),
           let repaired = String(data: latinBytes, encoding: .utf8),
           !repaired.contains("�") {
            return repaired.precomposedStringWithCanonicalMapping
        }
        return value
    }

    private static func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let repaired = repairText(value).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !repaired.isEmpty, !repaired.contains("�"),
              !repaired.hasPrefix("$("), !repaired.hasPrefix("${") else { return nil }
        return repaired
    }

    private static func usableName(_ value: String?) -> String? {
        guard let value, value.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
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

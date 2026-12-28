import Foundation
import ZIPFoundation

enum IPAInspectorError: LocalizedError {
    case cannotOpenArchive
    case appInfoNotFound
    case invalidInfoPlist

    var errorDescription: String? {
        switch self {
        case .cannotOpenArchive: return "无法打开 IPA 压缩包。"
        case .appInfoNotFound: return "IPA 中没有找到 Payload/*.app/Info.plist。"
        case .invalidInfoPlist: return "Info.plist 格式无效。"
        }
    }
}

final class IPAInspector {
    func inspect(_ ipaURL: URL) throws -> IPAInfo {
        let access = ipaURL.startAccessingSecurityScopedResource()
        defer { if access { ipaURL.stopAccessingSecurityScopedResource() } }

        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("IPA-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }

        guard let archive = Archive(url: ipaURL, accessMode: .read) else {
            throw IPAInspectorError.cannotOpenArchive
        }

        var infoData: Data?
        var appRelativePath: String?

        for entry in archive {
            let path = entry.path
            if path.hasPrefix("Payload/"), path.contains(".app/"), path.hasSuffix(".app/Info.plist") {
                var data = Data()
                _ = try archive.extract(entry) { chunk in data.append(chunk) }
                infoData = data
                appRelativePath = String(path.dropLast("Info.plist".count))
                break
            }
        }

        guard let data = infoData, let relative = appRelativePath else {
            throw IPAInspectorError.appInfoNotFound
        }

        guard let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            throw IPAInspectorError.invalidInfoPlist
        }

        let display = plist["CFBundleDisplayName"] as? String
        let name = plist["CFBundleName"] as? String
        let appName = display ?? name ?? ipaURL.deletingPathExtension().lastPathComponent

        return IPAInfo(
            fileName: ipaURL.lastPathComponent,
            appName: appName,
            bundleIdentifier: plist["CFBundleIdentifier"] as? String ?? "未知",
            version: plist["CFBundleShortVersionString"] as? String ?? "未知",
            build: plist["CFBundleVersion"] as? String ?? "未知",
            minimumOS: plist["MinimumOSVersion"] as? String ?? "未知",
            appPath: URL(fileURLWithPath: relative)
        )
    }
}

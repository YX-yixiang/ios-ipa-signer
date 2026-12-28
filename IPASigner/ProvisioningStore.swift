import Foundation
import Combine

struct ProvisioningProfileSummary: Identifiable {
    let id = UUID()
    let fileName: String
    let importedAt: Date
    let note: String
}

@MainActor
final class ProvisioningStore: ObservableObject {
    @Published private(set) var summary: ProvisioningProfileSummary?

    func importProfile(from url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }

        let data = try Data(contentsOf: url)
        guard !data.isEmpty else {
            throw NSError(domain: "ProvisioningProfile", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "描述文件为空。"])
        }

        // v0.1 safely imports and retains the original CMS-wrapped profile.
        // CMS verification and entitlement/device matching are planned for v0.2.
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Profiles", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let destination = folder.appendingPathComponent(UUID().uuidString + ".mobileprovision")
        try data.write(to: destination, options: [.atomic, .completeFileProtection])
        summary = ProvisioningProfileSummary(
            fileName: url.lastPathComponent,
            importedAt: Date(),
            note: "文件已安全导入；CMS 校验和设备授权匹配将在后续版本实现"
        )
    }
}

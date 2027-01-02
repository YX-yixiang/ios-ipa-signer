import Foundation
import SwiftUI

@MainActor
final class AppLibraryStore: ObservableObject {
    @Published private(set) var apps: [IPARecord] = []
    @Published var lastError: String?
    private let indexURL = AppPaths.root.appendingPathComponent("library.json")

    init() { load() }
    func fileURL(for record: IPARecord) -> URL { AppPaths.library.appendingPathComponent(record.storedFileName) }

    @discardableResult
    func importIPA(from sourceURL: URL) throws -> IPARecord {
        let storedName = "\(UUID().uuidString).ipa"
        let destination = AppPaths.library.appendingPathComponent(storedName)
        try FileImportService.copy(from: sourceURL, to: destination)
        do {
            let inspection = try IPAInspector.inspect(destination)
            let values = try destination.resourceValues(forKeys: [.fileSizeKey])
            let decodedFileName = sourceURL.lastPathComponent.removingPercentEncoding ?? sourceURL.lastPathComponent
            let normalizedFileName = IPAInspector.repairText(decodedFileName)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let safeFileName = normalizedFileName.isEmpty ||
                normalizedFileName.contains("�") ||
                normalizedFileName.rangeOfCharacter(from: .controlCharacters) != nil
                ? "\(inspection.displayName).ipa" : normalizedFileName
            let record = IPARecord(
                id: UUID(), fileName: safeFileName, storedFileName: storedName,
                displayName: inspection.displayName, bundleIdentifier: inspection.bundleIdentifier,
                version: inspection.version, build: inspection.build, fileSize: Int64(values.fileSize ?? 0),
                importedAt: Date(), executable: inspection.executable, minimumOSVersion: inspection.minimumOSVersion,
                platform: inspection.platform, deviceFamilies: inspection.deviceFamilies, packageType: inspection.packageType
            )
            apps.insert(record, at: 0)
            try save()
            return record
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    func remove(_ record: IPARecord) {
        try? FileManager.default.removeItem(at: fileURL(for: record))
        apps.removeAll { $0.id == record.id }
        try? save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let records = try? JSONDecoder().decode([IPARecord].self, from: data) else { return }
        apps = records.filter { FileManager.default.fileExists(atPath: fileURL(for: $0).path) }
    }

    private func save() throws {
        try JSONEncoder().encode(apps).write(to: indexURL, options: .atomic)
    }
}

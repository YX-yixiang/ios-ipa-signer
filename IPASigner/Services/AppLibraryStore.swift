import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppLibraryStore: ObservableObject {
    @Published private(set) var apps: [IPARecord] = []
    @Published var lastError: String?

    private let indexURL = AppPaths.root.appendingPathComponent("library.json")

    init() { load() }

    func fileURL(for record: IPARecord) -> URL {
        AppPaths.library.appendingPathComponent(record.storedFileName)
    }

    func importIPA(from sourceURL: URL) throws {
        let accessing = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessing { sourceURL.stopAccessingSecurityScopedResource() } }
        let inspection = try IPAInspector.inspect(sourceURL)
        let storedName = "\(UUID().uuidString).ipa"
        let destination = AppPaths.library.appendingPathComponent(storedName)
        try FileManager.default.copyItem(at: sourceURL, to: destination)
        let values = try destination.resourceValues(forKeys: [.fileSizeKey])
        let record = IPARecord(
            id: UUID(),
            fileName: sourceURL.lastPathComponent,
            storedFileName: storedName,
            displayName: inspection.displayName,
            bundleIdentifier: inspection.bundleIdentifier,
            version: inspection.version,
            build: inspection.build,
            fileSize: Int64(values.fileSize ?? 0),
            importedAt: Date()
        )
        apps.insert(record, at: 0)
        save()
    }

    func remove(_ record: IPARecord) {
        try? FileManager.default.removeItem(at: fileURL(for: record))
        apps.removeAll { $0.id == record.id }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let records = try? JSONDecoder().decode([IPARecord].self, from: data) else { return }
        apps = records.filter { FileManager.default.fileExists(atPath: fileURL(for: $0).path) }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(apps) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }
}

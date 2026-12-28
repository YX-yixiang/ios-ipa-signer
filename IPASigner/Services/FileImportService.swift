import Foundation

enum FileImportService {
    /// Copies a security-scoped Files-provider URL into app-owned storage.
    /// NSFileCoordinator is important for iCloud Drive and other file providers.
    static func copy(from sourceURL: URL, to destinationURL: URL) throws {
        let hasAccess = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if hasAccess { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let manager = FileManager.default
        try manager.createDirectory(
            at: destinationURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        var coordinationError: NSError?
        var copyError: Error?
        let coordinator = NSFileCoordinator(filePresenter: nil)
        coordinator.coordinate(readingItemAt: sourceURL, options: [], error: &coordinationError) { readableURL in
            do {
                if manager.fileExists(atPath: destinationURL.path) {
                    try manager.removeItem(at: destinationURL)
                }
                try manager.copyItem(at: readableURL, to: destinationURL)
            } catch {
                copyError = error
            }
        }

        if let copyError { throw copyError }
        if let coordinationError { throw coordinationError }
        guard manager.fileExists(atPath: destinationURL.path) else {
            throw CocoaError(.fileReadUnknown)
        }
    }
}

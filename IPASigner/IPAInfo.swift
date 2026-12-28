import Foundation

struct IPAInfo: Identifiable {
    let id = UUID()
    let fileName: String
    let appName: String
    let bundleIdentifier: String
    let version: String
    let build: String
    let minimumOS: String
    let appPath: URL
}

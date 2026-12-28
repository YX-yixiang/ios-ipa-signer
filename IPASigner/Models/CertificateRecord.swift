import Foundation

struct CertificateRecord: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var displayName: String
    var p12FileName: String
    var profileFileName: String
    var teamIdentifier: String
    var applicationIdentifier: String
    var expirationDate: Date?

    var expirationDescription: String {
        guard let expirationDate else { return "有效期未知" }
        return expirationDate.formatted(date: .abbreviated, time: .omitted)
    }
}

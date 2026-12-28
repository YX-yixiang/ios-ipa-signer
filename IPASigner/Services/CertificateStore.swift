import Foundation
import SwiftUI
import RorkSign

@MainActor
final class CertificateStore: ObservableObject {
    @Published private(set) var certificates: [CertificateRecord] = []
    @Published var lastError: String?

    private let indexURL = AppPaths.root.appendingPathComponent("certificates.json")

    init() { load() }

    func p12URL(for record: CertificateRecord) -> URL {
        AppPaths.certificates.appendingPathComponent(record.p12FileName)
    }

    func profileURL(for record: CertificateRecord) -> URL {
        AppPaths.certificates.appendingPathComponent(record.profileFileName)
    }

    func password(for record: CertificateRecord) -> String? {
        KeychainStore.read(for: record.id.uuidString)
    }

    func add(p12URL sourceP12: URL, profileURL sourceProfile: URL, password: String) throws {
        let p12Access = sourceP12.startAccessingSecurityScopedResource()
        let profileAccess = sourceProfile.startAccessingSecurityScopedResource()
        defer {
            if p12Access { sourceP12.stopAccessingSecurityScopedResource() }
            if profileAccess { sourceProfile.stopAccessingSecurityScopedResource() }
        }
        let p12Data = try Data(contentsOf: sourceP12)
        let profileData = try Data(contentsOf: sourceProfile)
        let profile = try RorkSigner.decodeProvisioningProfile(profileData)
        let identity = try SigningIdentity(pkcs12Data: p12Data, password: password)
        guard profile.containsDeveloperCertificate(for: identity) else {
            throw CertificateError.profileMismatch
        }
        guard !profile.isExpired() else { throw CertificateError.profileExpired }

        let id = UUID()
        let p12Name = "\(id.uuidString).p12"
        let profileName = "\(id.uuidString).mobileprovision"
        try p12Data.write(to: AppPaths.certificates.appendingPathComponent(p12Name), options: .atomic)
        try profileData.write(to: AppPaths.certificates.appendingPathComponent(profileName), options: .atomic)
        do {
            try KeychainStore.save(password, for: id.uuidString)
        } catch {
            try? FileManager.default.removeItem(at: AppPaths.certificates.appendingPathComponent(p12Name))
            try? FileManager.default.removeItem(at: AppPaths.certificates.appendingPathComponent(profileName))
            throw error
        }
        let record = CertificateRecord(
            id: id,
            displayName: identity.subjectCommonName,
            p12FileName: p12Name,
            profileFileName: profileName,
            teamIdentifier: profile.teamIdentifier,
            applicationIdentifier: profile.applicationIdentifier ?? profile.authorizedBundleIdentifier ?? "未知",
            expirationDate: profile.expirationDate
        )
        certificates.insert(record, at: 0)
        save()
    }

    func remove(_ record: CertificateRecord) {
        try? FileManager.default.removeItem(at: p12URL(for: record))
        try? FileManager.default.removeItem(at: profileURL(for: record))
        KeychainStore.delete(for: record.id.uuidString)
        certificates.removeAll { $0.id == record.id }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let values = try? JSONDecoder().decode([CertificateRecord].self, from: data) else { return }
        certificates = values.filter {
            FileManager.default.fileExists(atPath: p12URL(for: $0).path)
                && FileManager.default.fileExists(atPath: profileURL(for: $0).path)
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(certificates) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }
}

enum CertificateError: LocalizedError {
    case profileMismatch
    case profileExpired
    var errorDescription: String? {
        switch self {
        case .profileMismatch: return "P12 证书不在这个描述文件的 DeveloperCertificates 中，请确认两者是一套。"
        case .profileExpired: return "这个描述文件已经过期，不能用于签名。"
        }
    }
}

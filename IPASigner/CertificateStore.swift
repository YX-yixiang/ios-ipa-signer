import Foundation
import Combine
import Security

struct CertificateSummary: Identifiable {
    let id = UUID()
    let fileName: String
    let commonName: String
    let expiry: Date?
    let fingerprintNote: String
}

enum CertificateError: LocalizedError {
    case unreadable
    case wrongPassword
    case noIdentity

    var errorDescription: String? {
        switch self {
        case .unreadable: return "无法读取证书文件。"
        case .wrongPassword: return "P12 密码错误或文件格式不受支持。"
        case .noIdentity: return "P12 中没有可用的证书身份（证书与私钥）。"
        }
    }
}

/// Imports a PKCS#12 identity. The SecIdentity is retained in memory only.
/// Do not persist the P12 password or private key in UserDefaults or plain files.
@MainActor
final class CertificateStore: ObservableObject {
    @Published private(set) var summary: CertificateSummary?
    private(set) var identity: SecIdentity?

    func importP12(from url: URL, password: String) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }

        let data = try Data(contentsOf: url)
        let options = [kSecImportExportPassphrase as String: password] as CFDictionary
        var items: CFArray?
        let status = SecPKCS12Import(data as CFData, options, &items)

        guard status == errSecSuccess, let array = items as? [[String: Any]] else {
            throw CertificateError.wrongPassword
        }
        guard let first = array.first,
              let identityValue = first[kSecImportItemIdentity as String] else {
            throw CertificateError.noIdentity
        }

        // Security returns this dictionary value as a Core Foundation SecIdentity.
        let importedIdentity = identityValue as! SecIdentity
        identity = importedIdentity

        var certificate: SecCertificate?
        let certificateStatus = SecIdentityCopyCertificate(importedIdentity, &certificate)
        var commonName: CFString?
        if certificateStatus == errSecSuccess, let certificate {
            SecCertificateCopyCommonName(certificate, &commonName)
        }

        // Certificate validity-date extraction is intentionally left unset here;
        // the previous implementation used Security constants unavailable on iOS.
        summary = CertificateSummary(
            fileName: url.lastPathComponent,
            commonName: (commonName as String?) ?? "未命名证书",
            expiry: nil,
            fingerprintNote: "已导入到当前运行会话；私钥未写入普通文件"
        )
    }
}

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
              let importedIdentity = first[kSecImportItemIdentity as String] as? SecIdentity else {
            throw CertificateError.noIdentity
        }

        identity = importedIdentity
        var certificate: SecCertificate?
        SecIdentityCopyCertificate(importedIdentity, &certificate)

        var commonName: CFString?
        if let certificate {
            SecCertificateCopyCommonName(certificate, &commonName)
        }

        let expiry: Date? = {
            guard let certificate,
                  let values = SecCertificateCopyValues(certificate, nil, nil) as? [CFString: Any],
                  let validity = values[kSecOIDX509V1ValidityNotAfter] as? [CFString: Any],
                  let value = validity[kSecPropertyKeyValue] as? Date else { return nil }
            return value
        }()

        summary = CertificateSummary(
            fileName: url.lastPathComponent,
            commonName: (commonName as String?) ?? "未命名证书",
            expiry: expiry,
            fingerprintNote: "已导入到当前运行会话；私钥未写入普通文件"
        )
    }
}

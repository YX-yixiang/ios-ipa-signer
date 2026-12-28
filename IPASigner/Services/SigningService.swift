import Foundation
import RorkSign

struct SigningResult: Sendable {
    let outputURL: URL
    let signedCodeCount: Int
    let sealedBundleCount: Int
}

enum SigningService {
    static func sign(ipaURL: URL, certificate: CertificateRecord, p12Data: Data, profileData: Data, password: String) throws -> SigningResult {
        let profile = try RorkSigner.decodeProvisioningProfile(profileData)
        guard !profile.isExpired() else { throw SigningError.profileExpired }
        let identity = try SigningIdentity(pkcs12Data: p12Data, password: password)
        guard profile.containsDeveloperCertificate(for: identity) else {
            throw SigningError.identityNotAuthorized
        }
        let team = try RorkSigner.validatedTeamIdentifier(
            provisioningProfileData: profileData,
            credentialData: p12Data,
            password: password
        )
        guard team == certificate.teamIdentifier else { throw SigningError.teamMismatch }

        let output = AppPaths.signed.appendingPathComponent(
            "\(ipaURL.deletingPathExtension().lastPathComponent)-signed-\(Int(Date().timeIntervalSince1970)).ipa"
        )
        let options = BundleSigningOptions(
            rootProvisioningProfile: profileData,
            embedProvisioningProfiles: true,
            codeDirectoryHashingMode: .compatible
        )
        let report = try RorkSigner.signIPAWithIdentity(
            at: ipaURL,
            outputURL: output,
            identity: identity,
            options: options,
            archiveCompressionMode: .stored
        )
        guard FileManager.default.fileExists(atPath: output.path) else {
            throw SigningError.outputMissing
        }
        let attributes = try FileManager.default.attributesOfItem(atPath: output.path)
        guard let outputSize = attributes[.size] as? NSNumber, outputSize.intValue > 0 else {
            throw SigningError.outputMissing
        }
        return SigningResult(
            outputURL: report.outputArchiveURL,
            signedCodeCount: report.signedCodePaths.count,
            sealedBundleCount: report.sealedBundlePaths.count
        )
    }
}

enum SigningError: LocalizedError {
    case passwordUnavailable
    case profileExpired
    case identityNotAuthorized
    case teamMismatch
    case outputMissing
    var errorDescription: String? {
        switch self {
        case .passwordUnavailable: return "找不到证书密码，请重新导入证书。"
        case .profileExpired: return "描述文件已过期。"
        case .identityNotAuthorized: return "P12 私钥证书不在描述文件授权列表中。"
        case .teamMismatch: return "证书与描述文件的 Team ID 不一致。"
        case .outputMissing: return "签名引擎未生成有效的 IPA 文件。"
        }
    }
}

import Foundation

enum InstallEnvironment: String {
    case standardIOS = "普通 iOS"
    case enhanced = "增强环境（需验证）"
    case unknown = "未知环境"
}

struct CapabilityReport {
    let environment: InstallEnvironment
    let canSignArbitraryIPA: Bool
    let canInstallArbitraryIPA: Bool
    let explanation: String
}

/// Honest capability boundary. A normal App Store-style app cannot gain arbitrary
/// code-signing or installation privileges through public APIs.
protocol LocalSigningEngine {
    func sign(ipa: URL, identityAvailable: Bool, profile: URL) async throws -> URL
}

protocol LocalInstallationEngine {
    func install(signedIPA: URL) async throws
}

enum SignerError: LocalizedError {
    case unavailable(String)
    var errorDescription: String? {
        if case .unavailable(let reason) = self {
            return reason
        }
        return nil
    }
}

struct StandardIOSCapabilityDetector {
    func report() -> CapabilityReport {
        CapabilityReport(
            environment: .standardIOS,
            canSignArbitraryIPA: false,
            canInstallArbitraryIPA: false,
            explanation: "普通 iOS App 没有公开 API 对任意第三方 IPA 执行完整重签名或静默安装。"
        )
    }
}

/// Deliberately not a fake implementation. A compatible enhanced-runtime adapter
/// must be separately implemented, tested and legally distributed.
struct UnavailableLocalSigningEngine: LocalSigningEngine {
    func sign(ipa: URL, identityAvailable: Bool, profile: URL) async throws -> URL {
        throw SignerError.unavailable("当前构建尚未集成受支持环境的本地签名引擎。")
    }
}

struct UnavailableLocalInstallationEngine: LocalInstallationEngine {
    func install(signedIPA: URL) async throws {
        throw SignerError.unavailable("当前构建尚未集成受支持环境的安装适配器。")
    }
}

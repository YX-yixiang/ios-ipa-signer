import SwiftUI
import UIKit

private struct UDIDSession: Decodable {
    let session_id: String
    let profile_url: URL
    let status_url: URL
    let access_token: String
}

private struct UDIDStatus: Decodable {
    let status: String
    let udid: String?
    let version: String?
    let product: String?
}

struct DeviceInfoView: View {
    private var vendorIdentifier: String { UIDevice.current.identifierForVendor?.uuidString ?? "当前不可用" }
    @State private var isStarting = false
    @State private var isWaiting = false
    @State private var realUDID: String?
    @State private var message: String?
    @State private var session: UDIDSession?

    var body: some View {
        List {
            Section("本机信息") {
                LabeledContent("设备型号", value: UIDevice.current.model)
                LabeledContent("系统版本", value: UIDevice.current.systemVersion)
                LabeledContent("IDFV（非 UDID）", value: vendorIdentifier)
                    .font(.footnote).textSelection(.enabled)
            }
            Section("真实 UDID") {
                if let realUDID {
                    LabeledContent("UDID", value: realUDID)
                        .font(.footnote).textSelection(.enabled)
                    Button {
                        UIPasteboard.general.string = realUDID
                        message = "UDID 已复制。"
                    } label: {
                        Label("复制 UDID", systemImage: "doc.on.doc")
                    }
                } else {
                    Text("通过 Apple Profile Service 获取设备真实 UDID。安装的是临时设备识别描述文件，不会安装 MDM 管理或远程控制配置。")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button {
                        beginUDIDRegistration()
                    } label: {
                        HStack {
                            if isStarting || isWaiting { ProgressView() }
                            Label(isWaiting ? "等待设备确认…" : "获取真实 UDID", systemImage: "iphone.and.arrow.right.inward")
                        }
                    }
                    .disabled(isStarting || isWaiting)
                }
                if let message {
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }
                if isWaiting {
                    Button("我已在设置中安装描述文件，立即检查") {
                        Task { await checkUDIDStatus() }
                    }
                }
            }
            Section("获取步骤") {
                Text("1. 点击“获取真实 UDID”，下载设备识别描述文件。")
                Text("2. 按系统提示前往“设置 → 已下载描述文件”安装。")
                Text("3. 返回艺祥签，应用会自动查询结果并显示 UDID。")
            }
            Section("隐私说明") {
                Text("服务端只保存本次请求所需的随机挑战值和返回的设备标识；不读取照片、通讯录或其他个人内容。识别完成后可在“设置 → 通用 → VPN 与设备管理”移除描述文件。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("设备信息")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func beginUDIDRegistration() {
        isStarting = true
        message = nil
        Task {
            do {
                var request = URLRequest(url: BackendClient.baseURL.appendingPathComponent("api/v1/device/udid/sessions"))
                request.httpMethod = "POST"
                request.timeoutInterval = 15
                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                    throw URLError(.badServerResponse)
                }
                let created = try JSONDecoder().decode(UDIDSession.self, from: data)
                session = created
                isWaiting = true
                UIApplication.shared.open(created.profile_url)
                message = "描述文件已打开。请完成安装，然后返回本页。"
                for _ in 0..<36 {
                    try await Task.sleep(for: .seconds(5))
                    await checkUDIDStatus()
                    if realUDID != nil { break }
                }
                if realUDID == nil && isWaiting {
                    message = "暂未收到设备确认。请确认描述文件已安装后，点击“立即检查”。"
                }
            } catch {
                message = "无法启动 UDID 获取：后台服务暂不可用（\(error.localizedDescription)）。"
                isWaiting = false
            }
            isStarting = false
        }
    }

    @MainActor
    private func checkUDIDStatus() async {
        guard let session else { return }
        do {
            var components = URLComponents(url: session.status_url, resolvingAgainstBaseURL: false)!
            components.queryItems = [URLQueryItem(name: "token", value: session.access_token)]
            var request = URLRequest(url: components.url!)
            request.timeoutInterval = 10
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }
            let status = try JSONDecoder().decode(UDIDStatus.self, from: data)
            if status.status == "completed", let udid = status.udid, !udid.isEmpty {
                realUDID = udid
                isWaiting = false
                message = "设备识别成功。"
            }
        } catch {
            // Temporary network errors are retried by the polling loop.
        }
    }
}

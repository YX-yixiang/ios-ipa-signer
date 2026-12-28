import SwiftUI
import UIKit

struct DeviceInfoView: View {
    private var vendorIdentifier: String {
        UIDevice.current.identifierForVendor?.uuidString ?? "当前不可用"
    }

    var body: some View {
        List {
            Section("本机信息") {
                LabeledContent("设备型号", value: UIDevice.current.model)
                LabeledContent("系统版本", value: UIDevice.current.systemVersion)
                VStack(alignment: .leading, spacing: 8) {
                    Text("应用设备标识（IDFV）")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text(vendorIdentifier)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                    ShareLink(item: vendorIdentifier) {
                        Label("分享 / 复制设备标识", systemImage: "doc.on.doc")
                    }
                    .disabled(vendorIdentifier == "当前不可用")
                }
                .padding(.vertical, 4)
            }

            Section("关于 UDID") {
                Label("当前显示的 IDFV 不是真实 UDID", systemImage: "info.circle")
                    .foregroundStyle(.orange)
                Text("出于隐私和安全限制，普通 iOS App 不能通过公开 API 直接读取设备硬件 UDID。因此这里不会把 IDFV 冒充成 UDID。")
                    .font(.footnote).foregroundStyle(.secondary)
                Text("要获取真实 UDID，需要通过设备注册描述文件（Profile Service）让 iPhone 向 HTTPS 服务端提交设备信息，再由服务端返回 UDID。这个流程需要配置独立的 HTTPS 接口和描述文件，不能仅靠 App 内一段代码完成。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("设备信息 / UDID")
        .navigationBarTitleDisplayMode(.inline)
    }
}

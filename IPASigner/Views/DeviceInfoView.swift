import SwiftUI
import UIKit

struct DeviceInfoView: View {
    private var vendorIdentifier: String { UIDevice.current.identifierForVendor?.uuidString ?? "当前不可用" }

    var body: some View {
        List {
            Section("本机信息") {
                LabeledContent("设备型号", value: UIDevice.current.model)
                LabeledContent("系统版本", value: UIDevice.current.systemVersion)
                LabeledContent("IDFV（非 UDID）", value: vendorIdentifier)
                    .font(.footnote)
                    .textSelection(.enabled)
            }
            Section("获取真实 UDID") {
                Label("真实 UDID 获取流程尚未接通", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Text("iOS 不允许普通 App 直接读取硬件 UDID。必须通过 HTTPS 设备注册描述文件（Profile Service），由系统收集设备属性并回传给服务端验证。")
                    .font(.footnote).foregroundStyle(.secondary)
                Text("当前版本不会把 IDFV 冒充成 UDID。后台 Profile Service 尚未实现和部署，因此暂时不能提供真实 UDID 获取按钮。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("设备信息")
        .navigationBarTitleDisplayMode(.inline)
    }
}

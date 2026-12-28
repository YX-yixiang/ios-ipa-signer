import SwiftUI

struct AboutView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("当前版本") {
                    LabeledContent("应用", value: "iOS IPA Signer")
                    LabeledContent("版本", value: "0.2.0")
                    LabeledContent("最低系统", value: "iOS 16.0")
                    LabeledContent("签名核心", value: "RorkSign 0.6.6")
                }
                Section("隐私与安全") {
                    Label("IPA 和证书默认只保存在本机", systemImage: "iphone")
                    Label("P12 密码保存在设备钥匙串", systemImage: "lock.shield")
                    Label("签名不需要上传证书或 IPA", systemImage: "hand.raised")
                }
                Section("说明") {
                    Text("本版本实现 IPA 导入、基础信息读取、P12 与描述文件配对校验、本机重签名和 IPA 导出。OTA 安装、在线证书吊销检查、插件注入和高级元数据编辑尚未加入。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置与关于")
        }
    }
}

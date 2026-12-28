import SwiftUI

struct AboutView: View {
    @State private var release: ReleaseInfo?
    @State private var announcements: [Announcement] = []
    @State private var backendState = "尚未检查"
    @State private var isChecking = false

    var body: some View {
        NavigationStack {
            List {
                Section("当前版本") {
                    LabeledContent("应用", value: "iOS IPA Signer")
                    LabeledContent("版本", value: "0.2.0")
                    LabeledContent("最低系统", value: "iOS 16.0")
                    LabeledContent("签名核心", value: "RorkSign 0.6.6")
                }
                Section("更新与公告") {
                    LabeledContent("后台", value: backendState)
                    if let release, release.published {
                        LabeledContent("最新版本", value: release.version ?? "未知")
                        if let build = release.build { LabeledContent("构建号", value: build) }
                        if let notes = release.notes, !notes.isEmpty { Text(notes).font(.footnote) }
                        if let url = release.download_url {
                            Link("打开版本下载地址", destination: url)
                        }
                    }
                    if announcements.isEmpty {
                        Text("暂无公告").font(.footnote).foregroundStyle(.secondary)
                    } else {
                        ForEach(announcements) { item in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(item.title).font(.headline)
                                Text(item.body).font(.subheadline).foregroundStyle(.secondary)
                                Text(item.created_at).font(.caption2).foregroundStyle(.tertiary)
                            }.padding(.vertical, 4)
                        }
                    }
                    Button { Task { await checkBackend() } } label: {
                        if isChecking { ProgressView() } else { Label("检查更新与公告", systemImage: "arrow.clockwise") }
                    }.disabled(isChecking)
                }
                Section("隐私与安全") {
                    Label("IPA 和证书默认只保存在本机", systemImage: "iphone")
                    Label("P12 密码保存在设备钥匙串", systemImage: "lock.shield")
                    Label("签名不需要上传证书或 IPA", systemImage: "hand.raised")
                    Label("后台不可用时，本地签名功能仍可使用", systemImage: "wifi.slash")
                }
                Section("说明") {
                    Text("后台仅用于版本信息和公告；UDID 获取、IPA 导入、证书管理与签名均在本机完成。公告目前采用打开页面时主动检查，APNs 实时推送需后续配置 Apple 推送证书与服务端凭据。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置与关于")
            .task { await checkBackend() }
        }
    }

    @MainActor
    private func checkBackend() async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        do {
            async let fetchedRelease = BackendClient.fetchRelease()
            async let fetchedAnnouncements = BackendClient.fetchAnnouncements()
            release = try await fetchedRelease
            announcements = try await fetchedAnnouncements
            backendState = "连接正常"
        } catch {
            backendState = "暂不可用（本地功能不受影响）"
        }
    }
}

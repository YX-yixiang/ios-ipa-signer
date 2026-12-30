import SwiftUI

struct WorkbenchView: View {
    @EnvironmentObject private var library: AppLibraryStore
    @EnvironmentObject private var certificates: CertificateStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("芒果签")
                            .font(.largeTitle.bold())
                        Text("本机 IPA 签名与文件工作台")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 10)

                    HStack(spacing: 12) {
                        summaryCard(title: "应用包", value: "\(library.apps.count)", icon: "app")
                        summaryCard(title: "签名证书", value: "\(certificates.certificates.count)", icon: "checkmark.seal")
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("常用功能")
                            .font(.headline)
                        NavigationLink {
                            AppsView()
                        } label: {
                            actionRow(
                                title: "签名模式",
                                subtitle: "导入 IPA，选择证书并在本机重签名",
                                icon: "signature"
                            )
                        }
                        NavigationLink {
                            PackageModeView()
                        } label: {
                            actionRow(
                                title: "做包模式",
                                subtitle: "修改应用桌面名称并重新生成未签名 IPA",
                                icon: "shippingbox"
                            )
                        }
                        NavigationLink {
                            CertificatesView()
                        } label: {
                            actionRow(
                                title: "证书管理",
                                subtitle: "导入 P12 与匹配的描述文件",
                                icon: "checkmark.seal"
                            )
                        }
                        NavigationLink {
                            DeviceInfoView()
                        } label: {
                            actionRow(
                                title: "设备信息 / UDID",
                                subtitle: "查看设备信息与真实 UDID 获取说明",
                                icon: "iphone.gen3"
                            )
                        }
                        NavigationLink {
                            FilesView()
                        } label: {
                            actionRow(
                                title: "文件管理",
                                subtitle: "查看本机导入文件与签名输出",
                                icon: "folder"
                            )
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Label("隐私与安全", systemImage: "lock.shield")
                            .font(.headline)
                        Text("IPA、P12 和描述文件保存在 iPhone 本机。证书密码保存在系统钥匙串中；签名核心流程不依赖后台服务器。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
                .padding()
            }
            .navigationTitle("工作台")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        AboutView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("设置")
                }
            }
        }
    }

    private func summaryCard(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.tint)
            Text(value)
                .font(.title.bold())
                .contentTransition(.numericText())
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 16))
    }

    private func actionRow(title: String, subtitle: String, icon: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 42, height: 42)
                .background(.tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(.quaternary, lineWidth: 1)
        }
    }
}

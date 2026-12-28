import SwiftUI

struct CertificatesView: View {
    @EnvironmentObject private var store: CertificateStore
    @State private var adding = false

    var body: some View {
        NavigationStack {
            Group {
                if store.certificates.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "checkmark.seal")
                            .font(.system(size: 46)).foregroundStyle(.secondary)
                        Text("没有证书").font(.title3.weight(.semibold))
                        Text("添加 .p12 证书和与它匹配的 .mobileprovision 描述文件。密码只保存在本机钥匙串。")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("添加证书") { adding = true }
                            .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
                } else {
                    List {
                        ForEach(store.certificates) { certificate in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(certificate.displayName).font(.headline)
                                Text("Team ID：\(certificate.teamIdentifier)").font(.caption).foregroundStyle(.secondary)
                                Text("授权：\(certificate.applicationIdentifier)").font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                HStack {
                                    Label(certificate.expirationDescription, systemImage: "calendar")
                                    Spacer()
                                    Text("P12 + 描述文件已匹配").foregroundStyle(.green)
                                }
                                .font(.caption2)
                            }
                            .padding(.vertical, 4)
                            .swipeActions {
                                Button(role: .destructive) { store.remove(certificate) } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("证书管理")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $adding) { CertificateImportView() }
        }
    }
}

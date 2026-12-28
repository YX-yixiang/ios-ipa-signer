# iOS IPA Signer — v0.1

这是一个 SwiftUI 原生 iOS/iPadOS 工程起点。当前版本实现：
- 从「文件」App 导入 IPA
- 解压并读取 Payload/*.app/Info.plist（ZIPFoundation）
- 显示应用名称、Bundle ID、版本、最低系统版本
- 导入 P12 并解析证书身份（Security.framework）
- 导入 .mobileprovision 文件并保存到应用沙盒
- 清楚区分「IPA 分析/证书检查」与真正的重签名、安装

## 构建
1. 安装 Xcode 15 或更新版本（建议 Xcode 16+）。
2. 安装 XcodeGen：`brew install xcodegen`
3. 在本目录运行：`xcodegen generate`
4. 打开 `iOSIPASigner.xcodeproj`，设置自己的 Team / Bundle Identifier。
5. 选择 iPhone 或 iPad 模拟器/真机运行。

依赖：ZIPFoundation（由 Swift Package Manager 自动获取）。

## 重要技术边界
普通、未越狱 iOS App 没有公开 API 可对任意第三方 IPA 执行完整 Apple 代码签名并静默安装。
本项目 v0.1 不会谎称完成签名或安装；相关能力以独立协议预留。增强安装模式必须在真实、兼容且合法授权的环境中实现，并经过运行时检测。
Apple Developer / Enterprise 证书及描述文件仍受 Apple 的设备、用途、有效期和分发规则约束。不能绕过这些限制。

## 当前状态
- IPA 导入与元数据读取：已实现
- P12 导入与身份解析：已实现（仅内存持有身份，不将私钥明文写入文件）
- MobileProvision 导入：已实现文件导入；CMS 内容解析待后续版本
- 真正重签名：未实现
- 安装：未实现；普通模式由 iOS 系统限制

## GitHub Actions 云端构建
仓库包含 `.github/workflows/build-ipa.yml`。将项目推送到 GitHub 的 `main` 分支，或在 Actions 页面手动运行 `Build iOS IPA`，即可使用 GitHub 托管的 macOS runner 编译并生成未签名 IPA。完成后在该次 workflow 的 Artifacts 下载 `IPA-Signer-unsigned`。
该 IPA 是未签名构建产物，不能直接安装到普通 iPhone/iPad；安装需要适用的 Apple 签名与分发方式。不要把 P12 私钥或密码提交到仓库。

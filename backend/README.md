# IPA Signer 私有后台（第一阶段）

此目录是独立后台服务，不参与 iOS App 的本地 IPA 导入、文件管理、证书管理或签名流程。后台不可用时，这些本地能力应继续工作。

## 当前包含
- 健康检查：`GET /health`
- App 版本查询：`GET /api/v1/app/version`
- 管理员发布版本：`PUT /api/v1/admin/release`
- 创建 UDID Profile Service 会话：`POST /api/v1/udid/sessions`
- 获取临时 mobileconfig：`GET /api/v1/udid/profile/{session_id}.mobileconfig`
- 设备回传入口：`POST /api/v1/udid/callback/{session_id}`
- 私有设备记录查询：`GET /api/v1/admin/udid/sessions`

## 安全边界
- 所有管理 API 使用 `Authorization: Bearer <ADMIN_TOKEN>`。
- UDID 会话一次性使用，默认 10 分钟过期，并通过随机 Challenge 绑定回传。
- 回传内容必须是设备签名的 CMS/PKCS#7 DER 数据；服务端使用配置的 Apple Device CA 信任链验证签名后才接受 UDID。
- UDID 属于设备标识信息，只用于本人设备登记；不提供公开注册和公开设备查询。
- Profile Service 描述文件必须由服务器证书签名，并通过 HTTPS 交付。
- App 端不得把后台设为本地签名的前置依赖。

## 部署准备
CentOS 7 已停止官方维护。此服务以 Docker 容器隔离应用运行时，但容器不能消除宿主机操作系统未获安全更新的风险。生产部署前建议迁移到 AlmaLinux 9 / Rocky Linux 9，或至少把后台放在独立、受限的实例中，不与现有网站容器共用端口和数据目录。

1. 复制 `.env.example` 为 `.env`，设置 HTTPS 域名和高强度随机管理员密钥。
2. 创建 `secrets/` 并准备：
   - `profile-sign.crt` / `profile-sign.key`：用于签署 mobileconfig 的服务端身份凭据。
   - `apple-device-ca.pem`：用于验证设备 CMS 签名的 Apple Device CA 信任链。
3. 由 Caddy/Nginx 在宿主机终止 HTTPS，并仅反向代理到容器的 8000 端口。不要把 8000 直接暴露公网。
4. 执行 `docker compose up -d --build`。

> 注意：这是后端第一阶段代码骨架。正式连接 iOS App 前，必须用真实 iPhone 完成 Profile Service 端到端验证，尤其验证 Apple 设备证书链、CMS 编码及 iOS 对签名响应的接受情况。不能仅凭服务健康检查就宣称 UDID 功能已上线。

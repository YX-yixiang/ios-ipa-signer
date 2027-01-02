# 艺祥签后台

后台域名预留为 `https://sign.yixsc.cn`。后台与 iOS App 本地核心功能解耦：后台不可用时，IPA 导入、文件管理、证书管理和本地签名仍应继续工作。

## API
- `GET /health`：健康检查。
- `GET /api/v1/app/version`、`GET /api/v1/app/announcements`：公开版本和公告。
- `POST /api/v1/device/udid/sessions`：创建一次性设备识别会话。
- `GET /api/v1/device/udid/profile/{session_id}?token=...`：下发 Apple Profile Service 描述文件。
- `POST /api/v1/device/udid/profile/{session_id}?token=...`：接收设备签名属性，验证 CMS 签名和 Apple 根证书链及一次性 Challenge。
- `GET /api/v1/device/udid/sessions/{session_id}?token=...`：App 查询识别结果。
- 管理接口：`PUT /api/v1/admin/release`、`POST /api/v1/admin/announcements`、`GET /api/v1/admin/announcements`、`DELETE /api/v1/admin/announcements/{id}`。

## 启用真实 UDID 获取
1. 下载 Apple 官方根证书：`curl -fL https://www.apple.com/certificateauthority/AppleRootCA.cer -o backend/certs/AppleRootCA.cer`
2. 转换 PEM：`openssl x509 -inform DER -in backend/certs/AppleRootCA.cer -out backend/certs/AppleRootCA.pem`
3. 确认证书来源和指纹；不要用自签名证书替代。后端缺少根证书时会拒绝验证，不会退化为信任客户端传入的 UDID。
4. 设置 `PUBLIC_BASE_URL=https://sign.yixsc.cn`，并配置有效 HTTPS 反向代理到 `127.0.0.1:8000`。
5. 执行 `docker compose up -d --build`，验证 `https://sign.yixsc.cn/health`。
6. 在真实 iPhone 上完成“下载描述文件 → 设置中安装 → App 收到 UDID”的全流程测试。

设备只提交 UDID、系统版本和产品型号。会话使用随机 token 与一次性 challenge，默认 10 分钟过期。Profile Service 不启用 MDM 远程管理。识别完成后可在 iPhone“设置 → 通用 → VPN 与设备管理”移除临时描述文件。

## 部署和安全
- 本 compose 只绑定 `127.0.0.1:8000`，不会占用公网端口。
- IPA、P12、私钥和证书密码不上传后台；签名和文件管理仍在 iPhone 本机完成。
- UDID 会话过期后清理；应用核心功能不依赖后台在线。
- 不建议部署在已停止安全维护的 CentOS 7 主机；优先使用受支持的 Ubuntu LTS、Rocky Linux 或 AlmaLinux。
- Profile Service 的 CMS 证书链验证和安装回执仍必须在真实 iPhone 上验收后才能视为正式可用。

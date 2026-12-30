# IPA Signer 私有后台

后台域名预留为 `https://sign.yixsc.cn`。后台与 iOS App 本地核心功能解耦：后台不可用时，IPA 导入、文件管理、证书管理和本地签名仍应继续工作；真实 UDID 获取需要 HTTPS Profile Service 后台配合。

## 当前接口
- `GET /health`：服务健康检查。
- `GET /api/v1/app/version`：公开版本信息。
- `GET /api/v1/app/announcements`：公开更新公告。
- `PUT /api/v1/admin/release`：管理员发布版本。
- `POST /api/v1/admin/announcements`：管理员发布公告。
- `GET /api/v1/admin/announcements`：管理员查看公告。
- `DELETE /api/v1/admin/announcements/{id}`：管理员删除公告。

管理接口使用 `Authorization: Bearer <ADMIN_TOKEN>`。版本下载地址必须使用 HTTPS。

## 部署
1. 将 `sign.yixsc.cn` 的 DNS A/AAAA 记录指向准备部署后台的服务器。
2. 复制 `.env.example` 为 `.env`，设置高强度随机 `ADMIN_TOKEN`。
3. 使用 Docker Compose 启动 API：`docker compose up -d --build`。
4. 在服务器现有 Caddy/Nginx 中为 `sign.yixsc.cn` 配置 HTTPS，并反向代理到 `127.0.0.1:8000`。本 compose 仅绑定回环地址，不会占用公网端口。
5. 验证 `https://sign.yixsc.cn/health` 与版本/公告接口。

## 安全与边界
- 不在后台保存 IPA、P12、证书密码或设备 UDID。
- App 本地签名不上传 IPA 或证书。
- 真实 UDID 不能通过普通 iOS App 的公开 API 直接读取。获取流程需要 HTTPS Profile Service：服务端下发配置描述文件，iPhone 回传由设备证书签名的属性数据，服务端验证签名与一次性 Challenge 后返回结果。不能使用本机 loopback 方案冒充真实 UDID。该服务尚未完成部署与真机验证。
- 不建议把服务部署在已停止安全维护的 CentOS 7 主机上。优先使用受支持的 Ubuntu LTS、Rocky Linux 或 AlmaLinux 主机。
- 这是个人使用的基础后台 API，尚未包含可视化管理面板、账号体系、推送通知服务或生产级监控。

## 扩展约定
API 使用 `/api/v1` 版本前缀；后续新增用户、设备、云端配置等模块时独立增加路由和数据表，不将本地签名流程改为依赖服务器。

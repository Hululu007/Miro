# 放映室 ReelLog · 个人 VPS 极简增量同步服务

基于 **FastAPI + 单文件 SQLite** 构建，免登录、仅通过请求头 `X-ReelLog-Token` 鉴权，实现 Android 手机与 iPad 双端观影数据无冲突增量同步。

## 协议接口（严格对应 `docs/SPEC.md` 4.3）

所有 `/api/sync/*` 接口必须携带请求头 `X-ReelLog-Token: <个人密钥>`：

- `GET /health` — 健康检查（免鉴权）
- `GET /api/sync/version` — 返回当前全局递增 `version` 与 `updated_at`（冷启动极速校验）
- `GET /api/sync/pull?since_version=N` — 拉取 `sync_version > N` 的五表增量数据
- `POST /api/sync/push` — 批量推送变更：
  - `watch_sessions`：严格按 `session_id` 执行 `INSERT OR IGNORE`（只追加、永不覆盖）
  - `media_items` / `reviews` / `video_sources`：按 `updated_at` 较新者覆盖（LWW）
  - `timestamp_notes`：按 `note_id` 幂等写入（本地截图 `snapshot_path` 永不上传）

## 快速部署（Docker Compose）

```bash
cd server
export REELLOG_API_TOKEN="请替换为你自己的高强度随机密钥"
docker compose up -d --build
```

服务默认监听 `127.0.0.1:8787`，建议配合 `nginx.conf.example` 配置 HTTPS 反向代理，并在 App「暗房设置 → VPS 私有云同步」中填入地址与 Token。

## 运行服务端自动化测试

```bash
pytest server/test_sync_server.py
```

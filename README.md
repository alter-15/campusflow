# CampusFlow 校园单车潮汐感知与调度系统

面向校园共享单车潮汐现象的感知、预测与调度平台。前端 Vue3 + Vite + TypeScript，后端 FastAPI，数据库 SQLite（含主键、外键、索引与约束），实现预测 → 调度建议 → 工单执行 → 验收 → 报表审计的完整业务闭环与 6 角色权限控制。

## 公网部署链接

> 待部署完成后填写（例如：https://your-app.onrender.com）

## 测试账号

| 账号 | 角色 | 说明 |
|---|---|---|
| admin | ADM | 系统管理员 |
| dispatcher | DISP | 交通调度员 |
| algorithm | AI | 算法与数据管理员 |
| operator | OPS | 站点运维人员 |
| acceptor | ACC | 值班验收人员 |
| viewer | RO | 只读用户（评委推荐） |

- **本地便携包**：随包数据库已初始化，沿用首次初始化时设置的本地演示密码。若需重置密码（或不清楚原密码）：先停止服务，删除 `project/backend/data/campusflow_dev.db`，再双击 `一键启动.bat`，按提示设置不少于 12 位的新密码，系统会自动重新建表并生成演示数据。
- **公网部署**：由环境变量 `CF_DEMO_PASSWORD` 注入不少于 12 位的演示密码，首次启动自动初始化演示账号与数据。

## 快速启动

### 本地一键启动（Windows，免安装环境）
双击 `ai/readme/一键启动.bat`，首次启动自动准备便携 Python 与后端依赖，随后打开 `http://127.0.0.1:8000`。

### 公网部署（Render 免费层示例）
1. 将本项目推送至 GitHub 仓库（不要提交 `.env` 与 `*.db`）。
2. Render → New + → Web Service → 选择仓库，Region 选 Singapore。
3. Build Command：`pip install -r backend/requirements.txt`
4. Start Command：`cd backend && uvicorn app.main:app --host 0.0.0.0 --port $PORT`
5. 配置环境变量（见下表），部署后访问 `https://<服务名>.onrender.com`，健康检查 `/api/health`，接口文档 `/docs`。
6. 免费层 15 分钟无流量会休眠，首次唤醒约 1 分钟，答辩前请提前预热；本地磁盘在休眠/重启后重置，项目会自动重建演示数据。

## 环境变量

复制 `.env.example` 为 `.env` 后按需修改；生产环境请在平台后台配置，不要提交真实值。

| 变量 | 说明 |
|---|---|
| `CF_ENVIRONMENT` | `DEV` / `TEST` / `PROD`，默认 `DEV` |
| `CF_DATABASE_PATH` | SQLite 数据库路径 |
| `CF_DEMO_PASSWORD` | 首次初始化演示账号密码（≥12 位） |
| `CF_SESSION_HOURS` | 会话时长（小时） |
| `CF_PBKDF2_ITERATIONS` | 密码哈希迭代次数 |
| `CF_CORS_ORIGINS` | 允许的前端来源 |
| `CF_MODEL_PROVIDER_ENABLED` / `CF_MODEL_ASSET_REVIEWED` / `CF_MODEL_WEIGHTS_PATH` | 本地 YOLO 视觉识别开关与权重路径（默认关闭） |
| `MOONSHOT_API_KEY` | Kimi 云端 AI 建议的 API Key（未配置时仅 AI 建议离线，核心功能正常） |
| `VITE_API_BASE_URL` | 前端接口前缀，默认 `/api` |

## 数据库与备份

- 表结构定义与初始化数据见 `backend/app/database.py`，独立建表脚本见 `backend/schema.sql`。
- 备份：`cd backend && python scripts/backup.py`，使用 SQLite 在线备份接口生成 `backend/data/backups/campusflow_YYYYMMDD_HHMM.db`。
- 回滚：停止服务 → 用备份文件覆盖 `CF_DATABASE_PATH` 指向的数据库 → 重启服务。

## 目录结构

```
ai/
├── project/
│   ├── backend/    FastAPI 后端、服务层、SQLite 数据库、备份脚本
│   ├── frontend/   Vue3 + Vite 源码与生产构建产物 dist
│   ├── scripts/    一键启动与开发环境脚本
│   └── .env.example
└── readme/         一键启动/安装脚本、作品说明
```

## 答辩演示建议路径

登录（viewer 只读 / dispatcher 调度）→ 全校调度大屏 → 潮汐预测 → 调度建议与工单 → 我的工单/验收 → 报表与运行 → 讲清 RBAC 权限、工单状态机与数据库 ER 设计。

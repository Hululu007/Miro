# 放映室 ReelLog — 开发工作日志与会话交接文档 (WORKLOG.md)

> **最后更新**：2026-12-18  
> **GitHub 仓库**：`satakeaya63-source/Miro`（Flutter 项目根目录即为仓库根目录）  
> **当前总体进度**：✅ 阶段 1~5 全部完成 ｜ ✅ 多用户零知识加密云同步（Cloudflare Workers + R2）与截图 WebP 压缩按需同步升级完成  
> **最新验证状态**：`flutter analyze` 0 问题；`flutter test` **42/42 全部通过**；Cloudflare Worker `worker.test.mjs` **3/3 通过**；FastAPI 服务端测试通过

---

## 一、接手必读：核心约定与最高优先级规则

1. **视觉与 UI 权威优先级**：
   * **`docs/prototype.html` 是在 `docs/SPEC.md` 之后迭代定稿的最终视觉原型**。
   * 当 `docs/prototype.html` 与 `docs/SPEC.md` 在配色、布局层次、文案或视觉细节上存在冲突时，**一律以 `docs/prototype.html` 为准**。
   * 业务逻辑、表结构、计时状态机、同步协议与分阶段路线以 `docs/SPEC.md` 为准。
2. **全站视觉硬性红线（严禁触犯）**：
   * 严禁出现 `01`、`02`、`03` 等装饰性数字序列号（导航栏、胶卷、待看单、影库、设置等任何位置均不可出现）。
   * 严禁全局顶栏堆砌功能按钮（搜索、影视源、手动补录仅内嵌在「影库」内容流中）。
   * 严禁廉价渐变光晕与常规毛玻璃；坚持「先锋剧场版画 × 锈湖式神秘学平面构成」：高反差平涂色块、零圆角锐利边框、硬偏移阴影、极细工业/星象标尺线、轻度丝网颗粒。
3. **默认主题状态**：默认启动为 **夜间模式（`ThemeMode.dark`）+ 锈湖朱墨（`ReelThemeType.rusty`）**。

---

## 二、当前环境与已踩坑技术备忘（新会话务必遵守）

* **Toolchain**：Flutter `3.50.0` / Dart `3.14.0`（Android + iOS 双端目录已生成），本地 Linux 已预装 `libsqlite3.so`，可直接运行 Drift 内存库测试。
* **Flutter 3.50 Material 导入规范**：
  * `package:flutter/material.dart` 在 Flutter 3.47+ 已标记 deprecated；项目已统一使用 `package:material_ui/material_ui.dart`（已在 `pubspec.yaml` 中引入），后续新建 UI 文件请继续使用 `package:material_ui/material_ui.dart` 以保持 `flutter analyze` 零警告。
* **Riverpod 3.5 写法**：
  * 使用 `Notifier` / `NotifierProvider`；在 `ProviderScope(overrides: [...])` / `ProviderContainer(overrides: [...])` 中**不要写显式 `<Override>` 类型参数**（Riverpod 3.5 未直接公开导出该类型名，直接写字面量 `[...]` 让 Dart 推断即可）。
* **Drift 2.36 测试与代码生成**：
  * `dart run build_runner build` 可直接重新生成 7 个 `.g.dart` 文件（`--delete-conflicting-outputs` 参数已在新版移除）。
  * `flutter_test` 中监听了 Drift `Stream` 的组件测试，在测试结束卸载组件树后**必须调用 `await tester.pump(const Duration(milliseconds: 50))`**，否则 Drift `StreamQueryStore.markAsClosed` 产生的 `Duration.zero` 定时器会导致 `!timersPending` 断言失败或阻塞 `db.close()`（见 `test/widget_test.dart` 中的 `unmountAndFlushDriftTimers`）。
  * **Drift 一次性查询避坑**：在 `FutureProvider` 或 `testWidgets`（`FakeAsync`）中严禁使用 `dao.watchXxx().first` 做一次性读取（Drift `watch()` 依赖 `Timer(Duration.zero)` 推送首帧，会与 `FakeAsync` 死锁）；一律使用对应的 `.get()` 一次性方法（如 `ReviewDao.getActiveReviews()`）。
  * `flutter_svg` 对中文 `<text>` 支持不稳定：所有版画 SVG 中的中文/等宽文字均已拆为原生 Flutter `Text` 叠加在 `Stack` 上，SVG 仅负责纯矢量几何图形。

---

## 三、已完成阶段详情与代码地图

### ✅ 阶段 1：Flutter 项目结构、日夜三套版画主题与 Drift 本地数据库

* **文档归档**
  * `docs/SPEC.md` — 产品与技术开发规范
  * `docs/prototype.html` — 最终版日夜双态剧场版画交互原型（视觉权威）
* **日夜双态 × 三套版画主题系统（已对齐 `prototype.html` 最终色值）**
  * `lib/core/theme/reel_theme_type.dart` — `ReelThemeType`（`rusty` 锈湖朱墨 / `cobalt` 先锋钴蓝 / `silent` 暗房默片）
  * `lib/core/theme/reel_palette.dart` — `ThemeExtension<ReelPalette>` 含全部 6 套日夜色板、`lerp` 与 `context.reelPalette`
  * `lib/core/theme/reel_theme.dart` — 零发光、锐利边框 `ThemeData` 构造器
  * `lib/core/theme/poster_print_filter.dart` — 5×4 `ColorFiltered` 真实海报版画滤镜矩阵与 `PosterPrintFiltered`
  * `lib/core/theme/theme_controller.dart` — Riverpod `AppearanceController`（持久化主题、日夜模式、海报滤镜、全局徽标、手动打板开关至 `SharedPreferences`）
  * `lib/core/constants/reel_emblems.dart` — 10 枚片名前置版画 SVG 图标（锋芒星、弯月环、提灯星环、朱红飞鸟、棋局王冠、光圈之瞳、天鹅羽翼、剧场秘钥、几何沙漏、幕布双菱）
  * `lib/core/utils/duration_formatter.dart` — `HH:mm:ss`、紧凑时长与时钟时间格式化
* **Drift (SQLite) 数据库与基础聚合查询**
  * `lib/data/db/app_database.dart`（+ `.g.dart`）— `AppDatabase` (`schemaVersion = 1`)
  * `lib/data/db/db_provider.dart` — 数据库与 6 个 DAO 的 Riverpod Providers
  * **5 张核心表**（严格对齐 SPEC 4.1）：
    * `lib/data/db/tables/media_items_table.dart` (`media_items`)
    * `lib/data/db/tables/watch_sessions_table.dart` (`watch_sessions`，UUID v4 主键、只追加不覆盖)
    * `lib/data/db/tables/reviews_table.dart` (`reviews`)
    * `lib/data/db/tables/timestamp_notes_table.dart` (`timestamp_notes`)
    * `lib/data/db/tables/video_sources_table.dart` (`video_sources`)
  * **6 个 DAO**（均已生成 `.g.dart`）：
    * `media_dao.dart`（含 `hasAny()`、`watchActiveCarousel()`、`watchLibrary()`、`getAiringSchedule()`、`updatePlaybackProgress()`、`upsertIfNewer()`）
    * `session_dao.dart`（严格 `InsertMode.insertOrIgnore` 追加、批量导入、`getLatestTakeCount()` 供场记板 TAKE 显示）
    * `review_dao.dart`（软删除 `isDeleted` + `upsertIfNewer()`）
    * `note_dao.dart`（按作品与集数/时间戳排序）
    * `source_dao.dart`（按优先级排序 + 启停切换 + `upsertIfNewer()`）
    * `stats_dao.dart`（日/月/年/全部维度总览、精确放映日志、28 天月相热力图、24 小时星象作息分布、个人最高纪录殿堂、分区偏好、设备对比、追剧通关率、单部作品观影摘要）
  * **模型与种子数据**：
    * `lib/data/db/models/db_enums.dart`、`lib/data/db/models/stats_models.dart`、`lib/data/db/models/media_meta.dart`
    * `lib/data/db/seed/demo_seed_service.dart` — 首次空库幂等注入 `prototype.html` 的 6 部剧目、3 条初始场次、2 条票根影评、3 个初始影视源

---

### ✅ 阶段 2：5 枚纯矢量导航（含 iPad 横屏导轨）与首页剧场版画 UI

* **自适应导航壳层与通用版画组件**
  * `lib/app/app.dart`、`lib/main.dart` — 启动初始化 `SharedPreferences` + `AppDatabase` + `DemoSeedService.seedIfEmpty`
  * `lib/app/reel_shell.dart` — 响应式壳层（`< 720dp` 手机底栏；`>= 720dp` iPad 左侧 `70dp` 导轨含双框「映」字印章与竖排 `VPS·SYNC`）
  * `lib/core/widgets/reel_nav_icons.dart` — 5 枚纯矢量导航图标（选中态虚线星环 + 1.12x 缩放 + 45° 菱形点标）
  * `lib/core/widgets/print_grain_overlay.dart` — 全屏确定性丝网颗粒覆盖层（`IgnorePointer`）
  * `lib/core/widgets/print_poster_art.dart` — 2:3 竖版电影海报（支持真实网络封面与 6 部作品矢量版画回退 + 5×4 版画滤镜）
  * `lib/core/widgets/reel_star.dart` — 四芒星 `ReelStar` 与细框标签 `ReelIndexBox`
* **首页完整实现**
  * `lib/features/home/providers/home_providers.dart` — `homeCarouselItemsProvider`、`homePlaybillItemsProvider`、`activeTabProvider`
  * `lib/features/home/presentation/home_screen.dart` — 氛围径向微光、斜切底层、右上角标、胶卷与白百合联动
  * `lib/features/home/presentation/widgets/tilted_filmstrip_carousel.dart` — `-14°` 斜穿 35mm 物理胶卷（上下齿孔与 2:3 海报物理联动、拖拽惯性吸附、四角取景准星、左右步进箭头）
  * `lib/features/home/presentation/widgets/foreground_white_lily.dart` — 左上角 `IgnorePointer` 前景白百合（配星象虚线圆轨与微月相，随胶卷拖拽实时视差位移与摇曳回弹）
  * `lib/features/home/presentation/widgets/home_lower_stage.dart` — `30°/45°/60°` 量角标尺、片名前置徽标、游标卡尺进度条、斜纹硬阴影「ACTION · 继续播放」印章按钮、无序号「PLAYBILL · 剧院待看剧目」（iPad 横屏自动双列）
* **其余 Tab 当前状态**
  * 全部 5 个核心页面（首页 / 影库 / 统计 / 影评 / 设置）均已正式实装并接入 `ReelShell`，所有阶段性占位页均已移除。

---

### ✅ 阶段 3：`media_kit` 播放器、精确计时状态机、「ACTION」场记板过场与快门笔记

* **依赖与初始化**
  * 新增 `media_kit: ^1.2.6`、`media_kit_video: ^2.0.1`、`media_kit_libs_video: ^1.0.7`；`lib/main.dart` 启动时调用 `MediaKit.ensureInitialized()`。
  * **无头测试注入约定**：通过 `reelMediaEngineFactoryProvider`（`lib/features/player/engine/reel_media_engine.dart`）将生产态 `MediaKitReelEngine` 与可断言的 `SimulatedReelMediaEngine` 解耦；无真实直链或无 libmpv 硬件解码环境时自动平滑运行剧场海报预览放映态，确保 Linux CI 测试全绿。
* **核心引擎与状态机**
  * `lib/features/player/engine/reel_media_engine.dart` — `ReelMediaEngine` 抽象、`MediaKitReelEngine`（惰性创建 `Player` + `VideoController`，支持 `openStream`/`seek`/`setRate`/`takeScreenshot` 与无缝切源进度保留）及 `SimulatedReelMediaEngine`
  * `lib/features/player/engine/watch_timer_engine.dart` — 严格按 SPEC 4.2 实现精确计时状态机：
    * 仅在 `playing == true && buffering == false`（且前台活跃）时按秒累加 `wall_duration_sec` 与按倍速换算的 `media_duration_sec`；
    * 暂停或 `AppLifecycleState.paused` 切后台超过 **10 分钟** 自动切片结算当前 `watch_session`（经 `SessionDao.appendSession` 追加写入），恢复时分配新 UUID v4；
    * **防睡着检测**：连续有效播放超阈值（默认 2.5 小时 / 150 分钟）且无任何屏幕触控时持久化 `PendingSleepGuard`。
  * `lib/features/player/engine/sleep_guard_storage.dart` — `PendingSleepGuard` 模型与 `SharedPreferences` 持久化仓储；`SessionDao.correctSessionEndTime` 支持防睡着核对后局部修正结束时间（保持 `appendSession` 严格 `INSERT OR IGNORE`）
* **场记板过场、播放页与交互弹窗（视觉对齐 `docs/prototype.html` lines 1368–1599）**
  * `lib/features/player/presentation/action_clapper_overlay.dart` — 全屏 `OverlayEntry` 先锋版画场记板（-28° 铰链斜纹打板条砸下 + `HapticFeedback.heavyImpact()` + -14° 斜切主题色幕布扫屏；动态写入片名、集数、TAKE 遍数与开拍时间；自动模式 ~1.0s 无缝入画，手动打板模式支持点击或向下滑动打板条开播）
  * `lib/features/player/presentation/reel_player_screen.dart` — 暗房放映页（呼吸闪烁 `REC` 红灯、16:9 银幕画框与可拖动时间轴、三栏等宽遥测条、暂停/继续、倍速循环 `1.0x/1.25x/1.5x/2.0x`、无缝切源保留进度、快门笔记时间轴刻点与点击跳转、结束放映结算归档并同步 `MediaDao.updatePlaybackProgress`）
  * `lib/features/player/presentation/shutter_note_dialog.dart` — 冻结当前片内时间戳与可选截帧的快门笔记采集弹窗（写入 `NoteDao.addNote`）
  * `lib/features/player/presentation/source_switcher_dialog.dart` — 读取 `SourceDao.getEnabledSources()` 并支持直链输入（`m3u8`/`mp4`/本地路径）无缝切源弹窗
  * `lib/features/player/presentation/sleep_guard_dialog.dart` — 防睡着核对弹窗（按最后触控时间修正 / 快捷减时长 / 保留原纪录），已挂载在 `ReelShell` 启动及切回前台生命周期中自动检查弹出
  * `lib/features/player/presentation/reel_playback_launcher.dart` — 统一放映启动器，已接入首页、影库追更日历、猜你喜欢与海报网格，且在放映归档后自动触发静默 VPS 增量推送

### ✅ 阶段 4：统计中心模块化看板与实体电影票根影评页

* **统计中心模块化看板（对齐 `docs/prototype.html` 5.3 与 SPEC 3.4）**
  * `lib/features/stats/models/stats_module_config.dart` — 10 个内置统计板块（总览档案、光影编年史、30 枚观影徽章殿堂、精确放映日志、28 天月相热力图、24H 星象作息盘、个人最高纪录、黑胶分区偏好、手机 vs iPad 设备对比、追剧通关率）与 `StatsLayoutController`（持久化隐藏开关与拖拽排序至 `SharedPreferences`，严禁删除）
  * `lib/features/stats/models/reel_badges.dart` — 完整收录 `prototype.html` 全部 **30 枚观影徽章**（24 常规 + 6 隐藏），含 30 枚纯矢量几何版画 SVG 与基于真实 SQLite 数据的动态解锁评估引擎
  * `lib/features/stats/providers/stats_providers.dart` — `statsPeriodProvider`（`日/月/年/全部`）与响应式 `statsDashboardProvider`（实时聚合 `StatsDao`、年代编年史、连续放映天数与 30 枚徽章状态）
  * `lib/features/stats/presentation/stats_screen.dart` 及 `widgets/`：
    * `stats_card_shell.dart` — 锐利零圆角档案卡片与暗房星盘卡
    * `stats_overview_cards.dart` — 总览档案表、光影编年史（80s–20s 柱状标尺）、精确放映日志（带片名徽标与精确 `HH:mm:ss - HH:mm:ss`）、个人最高纪录殿堂、追剧通关率
    * `stats_visual_cards.dart` — 28 天 5 阶月相热力图（点击查看当日耗时）、暗房 24H 星象作息盘、黑胶分区环形图、手机 vs iPad 设备对比条
    * `badge_hall_card.dart` — 30 枚徽章殿堂（`全部(30)` / `已解锁` / `隐藏(6)` 筛选 + `揭晓隐藏成就` 开关 + 灰度锁态 + 点击弹出 196×196 高清典藏详情卡）
    * `module_manager_dialog.dart` — 支持 `ReorderableListView` 拖拽排序、上下微调与开关隐藏的板块管理弹窗
    * iPad 横屏（`>= 720dp`）自动切换双列看板布局
* **实体复古电影票根影评页（对齐 `docs/prototype.html` 5.4 与 SPEC 3.5）**
  * `lib/features/reviews/providers/reviews_providers.dart` — `reviewTicketsProvider`（关联作品与 A–Z 胶卷代号，零装饰数字序号）与 `mediaReviewContextProvider`（聚合 `StatsDao.getMediaWatchSummary` 与 `NoteDao.getByMediaId`）
  * `lib/features/reviews/presentation/widgets/cinema_ticket_card.dart` — 高拟真电影票根（骨白纸质版 `#F2EDE2` / 墨黑典藏版 `#13191B` 切换、左右半圆打孔缺口、虚线撕裂线、竖排条形码、竖排 `REEL · X`、`-12°` 朱红邮戳印章、四芒星评分）
  * `lib/features/reviews/presentation/widgets/ticket_composer_dialog.dart` — 印制/编辑/软删除票根弹窗，选择作品自动带入观影起止日期与累计耗时，支持一键 `[HH:mm:ss]` 引用快门笔记，保存/软删除后自动触发静默 VPS 增量推送
  * `lib/features/reviews/presentation/reviews_screen.dart` — 剧场票根册（骨白/墨黑筛选、单手快速翻面、iPad 横屏双列排布）
  * `ReviewDao.getActiveReviews()` — 新增一次性查询方法供 `FutureProvider` 与测试安全读取

### ✅ 阶段 5：影库完整 UI、元数据/开源源双轨、设置页补全、个人 VPS 同步服务与 CI 自动打包

* **新增依赖**
  * `dio`、`html`、`xpath_selector_html_parser`、`xml`、`flutter_inappwebview`
* **影库完整 UI 与手动补录（对齐 `docs/prototype.html` 5.2 与 2914–2943，零装饰序号）**
  * `lib/features/library/providers/library_providers.dart` — 分区筛选、关键词检索、本周追更日历、猜你喜欢计算与在线双轨检索控制器
  * `lib/features/library/presentation/library_screen.dart` — 内嵌在内容流中的轻量工具条（检索框 + 在线检索触发 + `源·N` 入口 + `+ 补录`）、本周追更日历横滑条、分区切换（全部/日漫/美漫/国产剧/电影）、`✦ FOR YOU` 猜你喜欢推荐条、2:3 海报网格（手机 2 列 / iPad 4 列，长按支持改状态、直链检索与网页嗅探）
  * `lib/features/library/presentation/widgets/manual_log_dialog.dart` — 场记板手动补录弹窗（支持选择现有剧目或新建片名入库，写入 `isManual: true` 场次并触发静默 VPS 推送）
  * `lib/features/library/presentation/widgets/library_online_results_panel.dart` — 在线 TMDB/Bangumi 元数据一键入库与开源影视源直链/嗅探结果面板
* **TMDB / Bangumi 元数据与开源影视源双轨**
  * `lib/features/library/services/metadata_models.dart`、`metadata_service.dart` — Bangumi API v0 与 TMDB API v3 并发检索、分区归一化、`computeRecommendation` 关联推荐与离线本地回退
  * `lib/features/sources/models/source_models.dart`、`services/rule_source_parser.dart` — 开源规则解析引擎（兼容 TVBox/MacCMS JSON API 规则与 Kazumi 风格 HTML XPath 规则及内联直链提取）
  * `lib/features/sources/services/webdav_source_client.dart` — WebDAV `PROPFIND` (Depth: 1) 与 `207 Multi-Status` XML 解析、Basic Auth 认证与视频文件过滤
  * `lib/features/sources/services/stream_url_sniffer.dart`、`presentation/webview_sniffer_screen.dart` — 纯 Dart 媒体流 URL 识别提取器与 `flutter_inappwebview` 网页直连/前端 fetch+XHR+video 嗅探兜底页（捕获直链一键交由 `media_kit` 播放）
  * `lib/features/sources/services/source_aggregator_service.dart` — 并发聚合全部已启用源检索 + 真实 HTTP 测速并按延迟自动重排 `video_sources.priority`
* **设置页补全与本地 JSON / CSV 导出**
  * `lib/features/settings/presentation/settings_screen.dart`（移除旧占位页）— iPad 双列 / 手机单列布局：外观与日夜三色系、10 枚片名徽标实时预览图鉴、VPS 私有云同步状态与一键校验同步、本地 JSON 完整备份与 UTF-8 BOM CSV 场次日志一键导出、开源影视源增删改查/启停切换与一键全源测速
  * `lib/features/settings/presentation/widgets/vps_config_dialog.dart`、`source_editor_dialog.dart` — VPS Endpoint / `X-ReelLog-Token` / TMDB Key / Bangumi Token 配置弹窗与多类型影视源编辑器
  * `lib/features/settings/services/data_export_service.dart` — 全表 JSON 备份与 UTF-8 BOM CSV 导出服务（自动剔除本地截图绝对路径）
* **零知识加密云同步（Cloudflare Workers + R2 无账号放映密钥模式）与剧照截图压缩按需同步**
  * **新增依赖**：`cryptography`、`flutter_image_compress`、`connectivity_plus`
  * **Cloudflare Workers + R2 服务端（`server/cf-worker/`）**：`wrangler.toml`（绑定 `REEL_BUCKET`）、`src/index.js`、`package.json`、`README.md`、`worker.test.mjs` — 实现 `GET /api/sync/:user_hash/version`、`GET /api/sync/:user_hash/pull?since=N`、`POST /api/sync/:user_hash/push`、`PUT/GET /api/sync/:user_hash/media/:note_id`（单文件硬限制 ≤ 500 KB 防滥用）。
  * **零知识端到端加密（`lib/features/sync/services/sync_crypto_service.dart`）**：自动生成高强度随机放映密钥（如 `REEL-XXXX-XXXX-XXXX-XXXX`）并支持自定义长密码；明文密钥永不离开本地，本地计算 `SHA-256` 前 32 位作为云端 `user_hash`，并通过 `PBKDF2-HMAC-SHA256` 派生 `AES-256-GCM` 密钥；增量文本包经 `JSON -> Gzip -> AES-256-GCM` 加密上传，截图经 `WebP -> AES-256-GCM` 加密为 `.enc` 上传。
  * **时间戳截图压缩与流量控制（`lib/features/sync/services/snapshot_sync_service.dart`）**：截图限制最大边长 `1080px`、转 **WebP (`quality: 75`)**，走独立异步上传队列并受设置页「同步时间戳截图（仅 Wi-Fi / 始终 / 关闭）」三态策略控制；其他设备仅在点开对应影评/快门笔记点击 `[截帧]` 时才从 R2 按需下载并本地解密缓存（`TicketComposerDialog` 已接入预览弹窗）。
  * **客户端状态与合并策略（`cloud_sync_config.dart`、`cloud_sync_service.dart`、`sync_providers.dart`、`cloud_sync_dialog.dart`）**：冷启动/回前台校验、退出播放/保存影评/手动补录/切后台静默同步；新设备输入同一放映密钥即可解密合并全部记录，严格保持 `watch_sessions` 按 `session_id` 只追加去重（`INSERT OR IGNORE`），其余表按 `updated_at` 较新者覆盖。
* **GitHub Actions 自动验证与双端打包**
  * `.github/workflows/build.yml` — 自动执行 `flutter analyze`、`flutter test`、Cloudflare Worker `node --test` 与服务端测试；推送至 `main` 或打 `v*` 标签自动构建 Android Release APK（通用包 + arm64-v8a）与 iPad / iOS 无签名 `.ipa`，打 `v*` 标签自动发布 GitHub Release

---

### ✅ 自动化测试覆盖（Flutter 42/42 + CF Worker 3/3 + FastAPI E2E 全部通过）
* `test/theme/reel_palette_test.dart`（7 项）：6 套 `prototype.html` 色板校验、`lerp`、5×4 滤镜矩阵、10 枚徽标 SVG、`AppearanceController` 持久化
* `test/db/app_database_test.dart`（9 项）：5 张表 CRUD、`watch_sessions` `INSERT OR IGNORE` 防覆盖、`upsertIfNewer` 时间戳冲突解决、`StatsDao` 全部 9 类聚合查询
* `test/widget_test.dart`（2 项）：手机 `390×844` 底栏 + 胶卷箭头切换 + 设置页切日间钴蓝；iPad `1024×768` 左侧导轨 + 胶卷横向拖拽
* `test/player/watch_timer_engine_test.dart`（4 项）：缓冲/暂停不计秒与倍速双轨统计、暂停 < 10 分钟复用 UUID 与 ≥ 10 分钟自动切片开新 UUID、切后台 ≥ 10 分钟自动切片、2.5 小时防睡着检测触发与触控清零及修正落库
* `test/player/player_flow_widget_test.dart`（3 项）：自动场记板 -> 播放页计时/暂停/倍速/无缝切源保留进度/快门笔记/归档全链路；手动打板模式等待下滑合板入画；下次启动自动弹出防睡着核对弹窗并修正 `watch_sessions`
* `test/stats/stats_dashboard_test.dart`（4 项）：`StatsLayoutController` 隐藏/拖拽排序持久化、30 枚徽章目录与实时 DB 解锁评估（含 03:33 隐藏成就）、手机端统计看板切换维度/徽章详情/隐藏揭晓/板块管理、iPad 横屏双列看板
* `test/reviews/reviews_ticket_test.dart`（2 项）：骨白/墨黑实体票根渲染与切换、印制票根自动带入观影汇总与一键引用快门笔记、软删除归档、iPad 横屏双列票根册
* `test/library/metadata_and_sources_test.dart`（6 项）：Bangumi + TMDB 并发元数据检索与分类归一化、本地高时长猜你喜欢回退、TVBox JSON API 与 Kazumi HTML XPath 规则解析、WebDAV `207 Multi-Status` XML 解析与鉴权、`StreamUrlSniffer` 直链嗅探与广告过滤、`SourceAggregatorService` 一键全源测速与优先级自动排序
* `test/sync/cloud_sync_and_snapshot_test.dart`（3 项）：放映密钥生成与 `SHA-256` 32 位哈希、`AES-256-GCM + Gzip` 密文加解密与错码鉴权失败拦截、双端零知识加密同步（验证云端不出现明文片名与密钥）、仅 Wi-Fi 截图流量策略拦截与切换 Wi-Fi 后 1080px WebP 压缩加密上传、设备 B 按需从 R2 下载并解密缓存截图、本地 JSON/CSV 导出校验
* `test/library/library_and_settings_widget_test.dart`（2 项）：手机端影库全链路（工具条、追更日历、分区、猜你喜欢、2:3 网格、手动补录、Bangumi 在线检索入库）；iPad 横屏设置页（一键开启放映密钥并自动派生 `user_hash`、切换截图同步策略、触发加密同步递增至 `SYNC v.2`、JSON/CSV 导出与一键全源测速）
* `server/cf-worker/worker.test.mjs`（3 项）：健康检查与 `user_hash` 格式校验、`version`/`push`/`pull?since=N` 增量密文流转、加密媒体 `PUT`/`GET` 与 500 KB 超限 `413` 拦截

---

## 四、部署与日常使用速查

1. **一键部署 Cloudflare Workers + R2 零知识云同步**：
   ```bash
   cd server/cf-worker
   npm install
   npx wrangler login
   npx wrangler r2 bucket create reellog-sync
   npx wrangler deploy
   ```
   部署后在 App「暗房设置 → CLOUD SYNC → 更换密钥 / 配置」填入 Worker URL，开启云同步即可自动生成放映密钥；在新设备输入同一密钥即可解密恢复全部观影档案与按需查看加密剧照截帧。
2. **自动构建安装包**：
   * 推送至 `main` 后，可在 GitHub Actions `ReelLog CI & Release Build` 下载 `reellog-android-apk` 与 `reellog-ipad-ipa` 构建产物；
   * 推送版本标签（如 `git tag v1.0.0 && git push origin v1.0.0`）将自动创建 GitHub Release 并附带 APK 与 IPA。



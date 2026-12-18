# 放映室 ReelLog — 开发工作日志与会话交接文档 (WORKLOG.md)

> **最后更新**：2026-12-18  
> **GitHub 仓库**：`satakeaya63-source/Miro`（Flutter 项目根目录即为仓库根目录）  
> **当前总体进度**：✅ 阶段 1 完成 ｜ ✅ 阶段 2 完成 ｜ ⏭️ 待进入 **阶段 3**  
> **最新验证状态**：`flutter analyze` 0 问题；`flutter test` **18/18 全部通过**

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
  * `lib/features/settings/presentation/settings_placeholder_screen.dart` — **已实装**日夜切换、三套版画色系、海报滤镜、手动打板开关与 10 枚徽标图鉴（阶段 5 再补影视源测速、VPS 同步配置与 JSON/CSV 导出）
  * `lib/features/library/presentation/library_placeholder_screen.dart` — 占位页（待阶段 3/5 实现）
  * `lib/features/stats/presentation/stats_placeholder_screen.dart` — 占位页（待阶段 4 实现）
  * `lib/features/reviews/presentation/reviews_placeholder_screen.dart` — 占位页（待阶段 4 实现）

### ✅ 自动化测试覆盖
* `test/theme/reel_palette_test.dart`（7 项）：6 套 `prototype.html` 色板校验、`lerp`、5×4 滤镜矩阵、10 枚徽标 SVG、`AppearanceController` 持久化
* `test/db/app_database_test.dart`（9 项）：5 张表 CRUD、`watch_sessions` `INSERT OR IGNORE` 防覆盖、`upsertIfNewer` 时间戳冲突解决、`StatsDao` 全部 9 类聚合查询
* `test/widget_test.dart`（2 项）：手机 `390×844` 底栏 + 胶卷箭头切换 + 设置页切日间钴蓝；iPad `1024×768` 左侧导轨 + 胶卷横向拖拽

---

## 四、后续待办路线与阶段 3 交接入口

### ⏭️ 下一步：阶段 3（场记板过场 + `media_kit` 播放器 + 精确计时状态机 + 快门笔记）
1. **接入点位置**：
   * 当前首页 `HomeScreen._handleLaunchMedia`（[home_screen.dart](file:///home/antigravity/reellog/lib/features/home/presentation/home_screen.dart)）与待看单点击事件目前弹出 SnackBar 占位——阶段 3 直接在此接入全局「ACTION」场记板 `OverlayEntry` 并转场至播放页。
   * 手动打板开关已持久化在 `appearanceControllerProvider.manualClapper`。
   * TAKE 观看遍数可直接调用 `sessionDao.getLatestTakeCount(mediaId)`。
2. **阶段 3 核心交付项**（视觉样式优先参考 `docs/prototype.html` lines 1503–1599）：
   * 添加 `media_kit`、`media_kit_video`、`media_kit_libs_video` 依赖（注意 Android/iOS 初始化与单测可注入 Mock/Fake 播放控制器，确保无硬件解码器的 Linux CI 测试仍能跑通计时状态机）。
   * **「ACTION」场记板过场 `OverlayEntry`**：0.9s~1.2s 动画，动态写入片名、集数、TAKE、精确开拍时间，斜纹打板条抬起砸下并触发 `HapticFeedback.heavyImpact()`，支持手动打板模式（点击/下滑打板条开播）。
   * **精确计时状态机**（严格按 SPEC 4.2）：
     * 仅在 `playing == true && buffering == false` 时每秒累加 `wall_duration_sec` 与 `media_duration_sec`（按倍速换算）。
     * 暂停或切后台超过 **10 分钟** 自动切片结算当前 `watch_session`（写入 `SessionDao.appendSession`），恢复时生成新 UUID v4。
     * **防睡着检测**：连续播放超阈值（如 2.5 小时）且无触控，下次打开弹窗询问修正结束时间。
   * **播放页 UI**：呼吸闪烁 `REC` 红灯、倍速切换、无缝切源（保留进度）、结束放映结算归档（同步更新 `MediaDao.updatePlaybackProgress`）、角落「快门」按钮记录 `TimestampNotes`（写入 `NoteDao`）。

### 后续阶段规划
* **阶段 4**：统计中心模块化看板（`日/月/年/全部`、板块开关与拖拽排序、精确放映日志、28 天月相热力图、24 小时星象作息盘、个人纪录殿堂、分区黑胶环图、设备对比、30 枚观影徽章殿堂——含 `prototype.html` 中 24 常规 + 6 隐藏徽章）+ 实体电影票根影评页（骨白/墨黑切换、两侧打孔缺口、竖排条形码、朱红邮戳、自动带入 `StatsDao.getMediaWatchSummary` 与时间戳笔记）。
* **阶段 5**：影库完整 UI（内嵌搜索/源状态/手动补录工具条、本周追更日历、猜你喜欢、2:3 网格）、TMDB/Bangumi 元数据、开源影视源双轨（JSON/XPath 解析 + `flutter_inappwebview` 嗅探 + WebDAV）、个人 VPS 同步后端（Go/FastAPI + SQLite + Docker Compose）与客户端增量同步队列、本地 JSON/CSV 导出、GitHub Actions 自动打包（Android APK + iPad IPA）。

---

## 五、新会话开场交接提示词（可直接复制）

```text
请先阅读 docs/WORKLOG.md、docs/SPEC.md 和 docs/prototype.html（注意：UI 与配色如有冲突，以最终版 docs/prototype.html 为准）。
目前阶段 1 和阶段 2 已完成且全部测试通过。请按阶段 3 的要求继续开发：集成 media_kit 播放器、精确计时状态机（含 10 分钟切片与防睡着检测）、「ACTION」场记板 OverlayEntry 过场动画（含手动打板模式）以及快门时间戳笔记，并补充单元测试后运行 flutter analyze 和 flutter test 验证。
```

# 浮窗隐藏文字背景 — 1.0.77+173

日期：2026-11-06。起点 master `256ba0827c83cb13a48574fce9d6f2e02962fa9d`，1.0.76+172，原有 66c2451 和 256ba08 均保留。本次只实现隐藏文字背景。

## 复杂度与实现

现有设置界面在原生伴生程序内，背景 FillRoundedRect 与文字 DrawTextLine 独立。新增一个布尔值，无新依赖、框架或配置文件。

- `lib/ui/reader/lyrics_overlay.dart`：LyricsOverlayTextStyle / copyWith 新增 hideTextBackground=false；LyricsOverlayPreferences 读写 `lyrics_overlay_hide_text_background`。旧配置缺项为 false，原透明度与其他偏好保留。启动 style IPC 下发，stdout styleChanged 解码与原防抖保存链路接收。
- `native/overlay_poc/ipc_pipe.h`、`ipc_pipe.cpp`：原 style 命令增加可选布尔字段，沿用协议版本 1；原 styleChanged 事件回传同名字段。
- `native/overlay_poc/main.cpp`：现有设置底部操作行增加“隐藏文字背景”选中式开关。HandleOverlayClick 切换、SendCurrentStyle 保存，重置时恢复 false。RenderOverlay 开启时跳过正文圆角背景，设置面板/悬停工具条保持可操作；文字绘制和原透明度值不变。
- Windows layered window 的全透明像素不能接收鼠标输入，因此只在原工具条行和缩放边缘的空白像素保留 1/255 alpha 命中区域，不修改已有文字像素。正文其余空白为全透明。开关不改变窗口位置、大小、字号、对齐或文本内容。
- 原生没有独立的“文字阴影”配置/绘制分支，本次不增加也不修改该能力；原 DrawTextLine 完全沿用。

## 验证

新增 8 项 Dart 测试（偏好 4、原生服务 4），并扩展原服务启动测试。复用原 EXE self-test 入口新增背景像素测试，无新测试框架。

| 检查 | 结果 |
| --- | --- |
| 默认关闭、旧配置迁移、开关 true/false 保存重载、其他配置与 copyWith 保留 | 通过 |
| 原生 styleChanged → Dart 保存、旧协议缺项 false | 通过 |
| 原生实际 Renderer 隐藏/恢复像素比较 | 三主题、16/48 字号、不同内容透明度、加粗/斜体/对齐通过；隐藏文字像素与原透明背景绘制相同，恢复后全部像素相同 |
| 原生命令处理/设置命中、开关/重置 | 通过；窗口位置尺寸不变 |
| 窄窗口 360 逻辑像素、96/120/144/192 DPI、透明度面板折叠/展开 | 开关布局与按钮无重叠，通过；不代表真实多屏 DPI 切换已验收 |
| 针对性测试 | 21 通过，明确设置 LEGADO_NATIVE_OVERLAY_EXE，实际运行原生测试 |
| 解压候选伴生程序 | 11 项服务/原生测试通过，show/正常 shutdown/立即重启及 true/false 配置下发通过 |
| 全量 Flutter | 1347 通过、5 跳过，最大并发 2 |
| dart analyze lib --fatal-infos | 隔离源码/profile 0 issue |
| Windows Release | 主目录构建成功，54.1 秒，EXE 1.0.77+173 |
| 编码与 diff | 6 个相关源码编码检查通过；无空白错误 |
| 测试副本一致性 | 518 个源码/测试/原生/构建配置文件逐字节一致 |

5 个环境跳过项：3 项外部书源需 RUN_LIVE_SOURCE_TESTS，1 项性能基准需 LEGADO_PERF，1 项 Web Service 需 LEGADO_WEB_SERVICE_URL。全量测试未设置原生 EXE，其平台门控测试直接返回；真实原生覆盖以两轮明确设置 EXE 的针对性结果为准。

首次主 profile 分析因 Dart perf 文件 errno 1920 导致分析服务退出（日志保留），未删除该文件；在隔离 profile 重跑成功。另一次分析命令未执行，原因是自动审批服务并发额度错误，随后串行执行。ZIP 验证探针首次没有处理既有 legado-windows/ 顶层目录，修正探针后 CRC、实际解压与全部文件哈希比对通过；发布脚本未改。

## 真实浮窗与未验收项

隔离原生进程 PID 28772，LOCALAPPDATA 指向本任务 profile，合成一句中文，经原 IPC 分别发送 false/true/false，屏幕截图证实文字保留、圆角背景消失与恢复。经带 requestId 的 shutdown 正常退出，退出码 0，无强杀；结束查询无阅读器/浮窗残留。

截图保存于系统临时目录：`C:/Users/yao/AppData/Local/Temp/codex-shot-2026-11-06_03-06-56.png`（隐藏）、`C:/Users/yao/AppData/Local/Temp/codex-shot-2026-11-06_03-07-40.png`（恢复）。探针初次遗漏协议 requestId，命令被拒绝，补齐后上述截图才确认成功；产品协议未改。

GUI 工具不枚举 WS_EX_TOOLWINDOW，未注入鼠标或键盘。因此实际设置按钮点击、真实拖动、跨显示器 DPI、背景图复杂场景观感、30 分钟连续听书及完整阅读器退出重开后的磁盘偏好仍需人工验收。已经验证偏好模拟存储重建、真实伴生进程重启及实际 IPC 绘制，不将其写成整机应用人工验收。原 BAT 路径仍指向本次主目录 Release，但本轮未启动完整阅读器，保护真实数据库和偏好。

## 候选与备份

使用现有 A7/A8 安全发布脚本 `-OutputDir build/candidate`，未修改脚本。ZIP CRC、实际解压、35 个文件全部比对通过；包含浮窗 EXE、所需 DLL、Flutter 资源及合法 JSON，不含数据库、书籍缓存、临时进度、日志或 INI。

- ZIP：`build/candidate/legado-windows-1.0.77-173-x64.zip`
- 大小：19,859,428 字节。
- SHA256：`5837169e141a090523712176c56ff01dd76635a87ed13c59cdaf1267b5cc3701`
- 清单：同名 `.manifest.json` / `.manifest.txt`，另有 `.sha256`。
- 主 EXE：167,936 字节，SHA256 `8c29569f673e944414e337382e7a9c9c2c7a6d9ab2be16e9a3c7149135168d47`。
- 伴生 EXE：116,736 字节，SHA256 `d22b0240c3829eb1eac5e62f50c723934afab0280b1d1836d7b0f8880bcd6214`。
- app.so：15,336,336 字节，SHA256 `9b30d4f80ef8b97d9a5d5507ade9dcea0402b8e074f0c1987e39e140f0a47812`。
- 修改前全引用备份：`build/local-backups/legado-all-refs-before-overlay-20261106-021654.bundle`，75,196,078 字节，42 个引用、完整历史，bundle verify/list-heads 通过。
- Bundle SHA256：`5545cbf788bb8e7da380eaea6728f6cd62e6df699756cfd3b46be281ab2a5d16`。

最终提交及一次普通推送结果写入交付回复与本地 evidence。保护清单含 420 个文件：数据库、缓存、进度、日志、偏好、原书、原 BAT、dist 及原有 9 个未跟踪文件，逐字节检查无变化；正式 dist 不覆盖，不创建正式发布标签。候选等待用户验收，本任务结束后不自动开发其他功能。

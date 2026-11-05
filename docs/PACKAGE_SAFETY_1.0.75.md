# A7/A8 发布脚本修复与候选验证

版本：1.0.75+171。基线：EPUB 独立提交 `f4c52bb88a6f00ad84894069601dd04cbbc85939`（1.0.74+170），已普通推送并 fetch 确认远端一致。

## 问题与最小修复

- **A7 成立**：TempProgressManager 把公共、私密进度写入 `data/temp_progress.json`、`data/temp_progress_private.json`。原脚本仅清理该目录的 SQLite 文件，整个 data 又在白名单内，因此这两份进度可进入 ZIP。现精确排除两文件，并递归拦截残留同名文件；不使用 `*.json` 排除规则。
- **A8 成立**：`LyricsOverlayService._show` 从主程序同目录启动 `legado_overlay_poc.exe`；`windows/CMakeLists.txt` 明确安装该目标。原脚本却删除它。现保留并列入白名单，缺失伴生程序或核心 Flutter 资源则报错，不生成不完整包。
- **直接相关自检**：原白名单放行整个 data，合成 `data/reading-notes.json` 可漏入；新增直属资源白名单，未知项拒绝打包。根 `native_assets.json` 实测含开发机绝对路径，且不在 CMake 安装清单，改为排除；保留运行资源 `data/flutter_assets/NativeAssetsManifest.json`。没有调整 Flutter、浮窗或阅读器业务代码，没有重构发布系统。
- 默认输出目录规则未改；本轮显式使用 `-OutputDir build/candidate`。正式发布仍需单独批准。

## 自动测试

`python scripts/test_package_release.py`：6 项通过。合成仓库只借用 EXE 版本资源，不运行伪造依赖；敏感数据均合成，未写入真实 Release。覆盖正常资源、两份进度、公共/私密 SQLite/WAL/SHM、日志与书籍缓存排除，合法 JSON 保留，浮窗保留，缺失浮窗/核心文件拒绝、嵌套残留进度拒绝、未知 data 文件拒绝、ZIP CRC/解压/逐文件一致、源目录及真实 dist 不变。临时测试和结果保留在 `build/package-qa/synthetic-*`。

Flutter 针对性 13 项通过；最初未设置原生 EXE 的条件用例仅执行其默认分支，因此后续另以候选原始浮窗 EXE 设置 `LEGADO_NATIVE_OVERLAY_EXE`，串行重跑 `native_overlay_service_test.dart`，7 项全部通过，含原生渲染、操作事件、1000 次压力事件、服务 show/hide 与重新打开。全量 1327 通过、5 项跳过（3 个外部真实书源、性能基准、Web Service 环境）；`dart analyze lib --fatal-infos` 0 issue。Flutter 全量并发限制为 2，原生测试为 1。

主工作区 Windows Release 构建成功，76.3 秒。EXE 167,936 字节，2026-11-05 23:38:14 +08:00，SHA256 `b98ac15c25dcf9e60eab4f4a185fc7f3486579ae752630d520ea05925989e20b`；app.so SHA256 `43df9f4fc965fcc74e9c78da169ed2377e043978434d09af32b6e89a7b906a31`。根 BAT 仍指向该 Release 目录，本轮使用解压候选验收，未再次从原 BAT 打开真实数据库。

## 实际候选与运行

使用修复后的发布脚本生成 `build/candidate/legado-windows-1.0.75-171-x64.zip`：

- 大小 **20,244,614 字节**。
- SHA256 **`677db2ff208de5d7cd5b4db39013e11143d5165d3a1fa287df4d0c77343345db`**。
- 35 文件：主程序、浮窗伴生程序、12 个 DLL、17 个 data/资源文件、4 个许可/说明。完整路径、大小和 SHA256 见相邻 `.manifest.json`。
- 包内集合与预期 35 文件完全相同，覆盖 CMake 安装清单；每个文件与本次 Release/文档逐字节相同，CRC 与解压后逐文件校验通过，无临时进度、数据库、缓存或日志。
- PE 依赖检查：浮窗依赖系统 USER32/GDI32/ADVAPI32/KERNEL32、UCRT 和 MSVC 运行库；本机运行验证通过。未验证全新无 VC++ 运行库的 Windows 环境，不宣称包在所有干净机器免运行库安装。

从 `build/package-qa/unpacked/legado-windows/` 启动包内原始 EXE（未修改 PE 身份、app.so 或依赖），PID36152，23:40:27。窗口可访问性树显示空书架；日志首帧 12ms，数据库明确在隔离解压目录，在线引擎 0。按 PID、路径和启动时间校验后 CloseMainWindow 正常退出，无强杀。Windows 偏好设置仍是系统原路径，本轮未操作设置，已核验其与数据库、书籍缓存合计 404 个保护文件 SHA256 不变。

浮窗探针把 LOCALAPPDATA 指向隔离目录，并核验固定命名管道的服务端 PID 属于本次进程。最终 PID46400 的窗口状态为 show 可见、hide 不可见、再次 show 可见；shutdown 后 exitCode 0。随后 PID50304 再次启动及 shutdown，exitCode 0。原生服务测试的进程也已退出，最终 23:58 命令行查询阅读器/浮窗进程为 0。

最初自编探针存在读写阻塞及遗漏 requestId，相关尝试不能计为通过；两个自有实例以 WM_CLOSE 正常退出后，修正探针重新验证。GUI 工具 `list_windows/list_apps` 未返回浮窗对象，故没有使用猜测句柄或坐标拖动。**真实拖动及视觉验收未完成**，须用户在候选版验收；可见性、IPC 和自测不替代这一项。

证据：`build/package-qa/evidence/` 下 `package-tests.log`、`package-actual.log`、`candidate-manifest.json`、`release.json`、`release-build.log`、`targeted.log`、`full-tests.log`、`analyze.log`、`native-overlay-live.log`、`overlay-window-verification.json`、`main-start.json`、`main-exit.json`、`process-final.json`、`overlay-dependencies.txt`。本轮原 9 个用户未跟踪文件和正式 dist 保留，候选未覆盖正式版。

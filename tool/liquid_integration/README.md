# 光汐正式接入：开发验证入口

这是独立工作树的开发验证工具，不是正式发布。产品入口仍为 `lib/main.dart`。

- `render_test.dart`：真实 `MainPage` / `BookshelfPage` / Providers / 内存 Drift DAO，11 本原始展示书目及 SHA 核验封面；只向 Flutter 图像缓存提供相同图片，不伪造页面组件。
- `native_main.dart`：调用生产 `main()`，仅将 Windows 偏好、插件缓存路径和工作目录隔离，使用人工身份的书架副本。无沙箱标记时拒绝启动。原生截图为运行中的 Flutter `RenderRepaintBoundary.toImage`，不是 HTML，也不是桌面遮挡截图。
- `package_evidence.py`：只缩放/拼接真实栅格，复核 V1 材质和颜色 getter、原四主题八图完全不变。
- 专项测试：`test/ui/bookshelf/optical_integration_test.dart`，包含真实设置入口、重载、正文配置、排序缩放、作者悬停/穿透、状态保持、右键、分组和长列表。

在该工作树执行（PowerShell 7）：

```powershell
pwsh -File tool/liquid_integration/flutter_isolated.ps1 test test/ui/bookshelf/optical_integration_test.dart
pwsh -File tool/liquid_integration/flutter_isolated.ps1 test tool/liquid_integration/render_test.dart
python tool/liquid_integration/package_evidence.py
pwsh -File tool/liquid_integration/flutter_isolated.ps1 build windows --release --no-pub -t tool/liquid_integration/native_main.dart
# 首次创建开发版副本；以后仅把明确的构建文件复制到此目录，不清理用户文件。
Copy-Item build/windows/x64/runner/Release build/liquid-integration/native-release -Recurse
pwsh -File tool/liquid_integration/run_development.ps1
```

人工验收请运行 `run_development.ps1`，它指向 `build/liquid-integration/native-release/legado_windows.exe`。数据全部位于 `build/liquid-integration/native-sandbox/`，可正常切换主题和重启。不要用主目录 BAT 验收本开发版；本轮没有更新它。

`run_development.ps1 -Verify save` 和 `-Verify restore` 分别通过生产 Provider 保存主题及启动新进程校验恢复、导出画面并经原关闭钩子退出。它们不模拟桌面鼠标点击。`-ResetAppearance` 只重置此开发沙箱中的外观，不是正常启动所必需。

常规生产入口已另行构建到该工作树 `build/windows/x64/runner/Release/`。它没有开发路径替换，不能用它声称真实用户环境已验收；主工作区同名目录仍是 1.0.96+192。

本机原 `%LOCALAPPDATA%/Dart/perf/` 发生 Analysis Server 关闭删除异常。`flutter_isolated.ps1` 只为子进程使用独立缓存规避它，不删除原 perf 文件、不改系统环境、SDK 或 pre-push。正常推送也应在同样的进程环境中执行，保留原钩子。

公平对照：宽窗 1280×800 logical / DPR2 / 100%文字；窄窗 640×720 / DPR1.5 / 125%文字；同封面及系统字体显式加载。原生验证为 1185⅓×762⅔ / DPR1.5，应与组件对照分开说明，不拿不同尺寸的原生旧图计算视觉结论。

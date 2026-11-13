# 光汐 V1 正式主题接入 · 1.0.99+195

这是隔离开发验收版，未合并、未发布。

1. **Git 与环境**：主区实际为 `feat/liquid-v4-waterline / 0e7f6a14 / 1.0.96+192`，保留已有修改。整合在 `build/codex-liquid-study` 的 `codex/liquid-optical-study`；先经原钩子正常补推交接 `8b74b10b`。原 Dart perf 关闭删除异常未根治，仅对命令子进程隔离缓存，未删文件或改钩子。最终提交/远端/Bundle 核验见本机 `build/liquid-integration/evidence/git-delivery.json`。

2. **实际范围**：追加第五主题“光汐”（optical），接入 `AppTheme`、`MainPage`、`BookshelfPage` 与共享 `optical_chrome.dart`。背景、玻璃材质文件和16个颜色 getter 与 `fff580ed` 一致，保留V1折光、底部弧线、深色水光、导航、书卡、搜索及空间关系。原搜索、四种排序、全部分组、导入、阅读、右键和批量操作接原回调；切换/切页保留状态及滚动。未引入V2视觉参数，未改Provider、DAO、正文或Windows代码。

3. **两项独立修复**：排序行按文字缩放增长，100%保持V1卡片起点，125%及长排序文字不裁切并右对齐；作者原单行省略展示外包Tooltip，不改书卡布局，Flutter鼠标悬停和提示不挡选择已验证。没有用整个V2文件覆盖V1。

4. **选择与恢复**：原四主题存储名不变，旧用户不自动切换，新装仍按原quietLibrary默认规则。设置入口列出五主题；组件重载及两个独立Release进程验证主题/明暗保存、正常关闭、重启首帧恢复。24项阅读字段与单书配置哨兵保持。

5. **视觉证据**：以下左为V1、右为正式组件；同11本书/封面/字体、1280×800 logical、DPR2、文字100%，均为真实Flutter，无HTML。整页观察未见明显材质或空间偏差；标签有业务差异：演示“在线”换成真实分组入口、排序接原选项、本地信息为实际阅读进度、页脚接主菜单。不能声称V1两图完全同像素。

   [浅色前后对照](screens/before-after-light.jpg) · [深色前后对照](screens/before-after-dark.jpg) · [多选](screens/dark-selection.jpg) · [窄窗/125%](screens/light-narrow-dpi150-text125.jpg)

   原四主题浅深八图RGB逐像素差为0（包括B）；全部18张正式组件原图在 `build/liquid-integration/after/`。原生5图来自运行中的Flutter栅格导出，尺寸1185⅓×762⅔/DPR1.5，只证明原生运行/恢复，不拿不同尺寸旧图作公平对照。[恢复画面](screens/optical-dark-restarted.jpg)

6. **工程验证**：原主题/样板/导航专项57、新接入专项10；全量1588通过、21环境跳过、0失败；严格分析0问题。正常/悬停/多选、窄窗、120本长列表、分组、右键及滚动恢复通过。常规与沙箱入口Windows Release均成功，EXE两处版本均1.0.99+195；二进制与日志摘要见 [validation.json](evidence/validation.json)。原始失败迭代日志保留。

7. **验收入口及限制**：在隔离工作树运行 `pwsh -File tool/liquid_integration/run_development.ps1`；EXE为 `build/liquid-integration/native-release/legado_windows.exe`，数据仅在 `native-sandbox/`。501保护文件和主区branch/HEAD/status不变；主区EXE仍1.0.96+192，BAT/dist/真实数据未动。桌面激活失败后未继续输入，真人鼠标、拖窗及长时体验仍待验收；其他页面仅沿用通用主题，未全面做光汐适配。完成交付后停止，等待用户决定。

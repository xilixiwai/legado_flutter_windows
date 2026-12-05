# 月隐山海｜唯一主题与布局规范

本文是「月隐山海」主题外观和共享布局的唯一权威参考。主题索引见 [README.md](README.md)，全应用页面入口及逐页换肤核对见 [PAGE_FEATURE_MAP.md](PAGE_FEATURE_MAP.md)，可替换槽位和新增主题工作法见 [THEME_SYSTEM_GUIDE.md](THEME_SYSTEM_GUIDE.md)。当前实现状态以代码为准，任务及验收状态以 [WORK_LOG.md](../WORK_LOG.md) 为准。

| 属性 | 当前定型 |
| --- | --- |
| 唯一应用主题 | `AppVisualProfile.moonHiddenSea`，位于 `lib/ui/theme/app_theme.dart`；应用明暗可切换，旧 `liquid`／`optical` 不再是可选主题 |
| 主题目标 | 东方山海连续场景、银蓝透明染色、清楚细边与轻量控件；背景要真实透出，文字和被覆盖的下层控件不能串入 |
| 布局依据 | 当前月隐山海应用壳层和阅读器布局；全主题共享，不创建另一套主题专属导航或阅读布局 |
| 主题底图 | `AppBackgroundCatalog` 读取清单中的背景资源；默认资源声明在 `lib/ui/theme/app_background_config.dart`，应用场景只由 `AppThemeBackdrop` 绘制 |
| 正文外观 | 与应用外壳背景、明暗和玻璃透明度分开；正文值仍由阅读配置控制 |

## 唯一共享布局骨架

源码锚点：`lib/ui/theme/moon_chrome.dart` 的 `MoonFrame`、`lib/ui/theme/moon_window_chrome.dart` 的 `MoonWindowChrome`、`lib/config/app_constants.dart` 的 `MoonWindowLayout`、`lib/ui/theme/moon_theme.dart` 的 `MoonThemeTokens`，以及 `lib/ui/reader/read_page.dart` 的阅读器组装。

| 区域 | 标准结构与规则 |
| --- | --- |
| 场景合成 | `LegadoApp` 在 `lib/main.dart` 的 `MaterialApp.builder` 中建立 `MoonSceneScope` 与 `MoonWindowChrome`；[`lib/ui/theme/app_background.dart`](../../lib/ui/theme/app_background.dart) 的 `AppThemeBackdrop` 由 `backdropBuilder` 放在 Navigator 内容后方。它是一处全应用共享底图，不给每个页面、卡片或弹层各铺一张山水图。阅读纸面按自己的配置绘制在共享场景之上。 |
| 主框架 | `MoonFrame` 用真实 `Row` 并排放侧栏和 `Expanded(child: child)` 内容区。侧栏右边只有一条分界线；导航栏贴着窗口边缘，不添加第二条装饰线或整列雾面。窄宽度采用同一导航结构的紧凑态。 |
| 侧栏开关 | `MoonFrame` 在侧栏分界线垂直中心压边放置单一 `moon-sidebar-toggle`；按钮随侧栏收起／展开，不在顶部、底部或内容区另放副本。 |
| 顶栏 | `MoonWindowChrome` 固定 `MoonWindowLayout.captionHeight = 52`。书架主页面在根路由可见时，标题栏居中显示 36 DIP 搜索框，并由 [`lib/ui/theme/moon_shelf_search.dart`](../../lib/ui/theme/moon_shelf_search.dart) 的 `MoonShelfActions` 在旁边提供刷新和月亮图标按钮；该按钮只切换应用深浅，不替代正文阅读配置。其他路由不显示书架搜索和这组动作。窗口拖动／标题区及原生最小化、最大化、关闭按钮保留（每个命中区 `44×44`）。 |
| 阅读器 | `ReadPage` 保留既有阅读视口与业务手势。目录／书签／正文搜索由 `ReaderDrawer` 作为贴边覆盖面板打开；阅读控制与目录的尺寸、点击、滚动和正文绘制不能被主题外观层改写。 |
| 正文与应用背景 | `lib/ui/theme/moon_reader_window_scope.dart` 的 `moonReaderDisplayConfig` 与阅读配置负责正文纸色、图片、文字和夜间显示；`ReadPage` 负责实际正文绘制。切换外壳明暗、背景或玻璃透明度不得反向覆盖正文设置或触发分页、章节和位置重算。 |
| 目录栏与工具栏 | 目录／书签／搜索栏和阅读工具栏按功能边界贴阅读区域边缘；继续使用共享场景及各自局部银蓝材质，不额外复制底图，不扩成侧栏外的整页底托。源码分别见 `lib/ui/reader/reader_drawer.dart`、`lib/ui/reader/read_page.dart`、`lib/ui/reader/widgets/reader_chrome.dart`。 |

### 场景、颜色和材质规则

- 应用外壳明暗来自 `ReadConfigProvider.isAppDarkMode`。`MoonSceneScope.needsTextBacking` 是明亮或需深色字支撑场景的共享派生状态，根部当前按自选底图或正向加亮设置计算；它不同于应用深色模式，也不同于正文夜间模式。
- `MoonThemeTokens.dark`、`MoonThemeTokens.lightScene` 分别参与深浅外壳和场景前景适配。亮场景使用 `#19365D` 主字、`#29496F` 次字；暗场景使用白色主字与浅色次字。新场景必须核对实际明暗及对比，不能只按“应用处于浅色模式”假设背景一定亮。
- 普通玻璃材质采用低 Alpha 银蓝表面和细边；选中、悬停、焦点、警示、展开菜单分别有清晰角色。展开菜单可用较深的局部承托及白字，不把其 Alpha 套到所有页面。Alpha 表示不透明度，不能把透过率与不透明度混称。
- 全屏内容不得以全栏白雾、复制背景图或未确认的混合模式模拟玻璃。仅可在已确认的局部遮挡范围使用现有合成处理；不得给阅读正文新增持续模糊、装饰动画或竞争手势层。

### 阅读悬浮窗是独立原生合成作用域

阅读页的入口位于 `lib/ui/reader/read_page.dart`；Dart 状态、SharedPreferences 和 IPC 在 `lib/ui/reader/lyrics_overlay.dart`，Windows 原生绘制与命中测试在 `native/overlay_poc/main.cpp`，数据流说明见 `native/overlay_poc/README.md`。它浮在其他 Windows 应用上，不能裁掉或假设能模糊其他窗口的文字，因此不继承应用内共享底图，也不直接套用应用玻璃的低不透明度。

- 悬浮窗正文与窗口 Alpha 保持 `255`；`backgroundOpacity` 只控制窗体背景。历史 `contentOpacity` 值不再使文字变透明。
- 原生设置面板与正文控件由窗口自身绘制；关闭背景或把背景滑块调至 **`0%`** 时，背景可透明，文字仍为实心可读字形，并保留必要轮廓。装饰随背景透明度变化，文字不随之变淡。
- 设置面板中的背景透明控制只由该原生窗口控制；其持久化和协议是独立于 `UiAppearance.panelOpacity` 的第二个视觉作用域，而不是应用页面上另一个共享玻璃滑块。

## 视觉验收与证据边界

换肤或调整共享视觉包装时，按[页面功能地图](PAGE_FEATURE_MAP.md)核对实际可达的页面、弹层、抽屉、菜单与原生窗口；按本页和[主题系统指南](THEME_SYSTEM_GUIDE.md)检查亮暗外壳、亮场景、底图及局部透明度的组合。检查共享背景是否连续透出、覆盖区下层文字或控件是否干扰前景，并保留已有 Provider、路由、交互和原生协议行为。

| 证据类型 | 能支持的结论 | 不能替代 |
| --- | --- | --- |
| 源码检查、静态分析、局部测试 | 对应路径的结构、配置或交互行为符合断言 | 全应用视觉接受、未覆盖入口或 Windows 实际输入 |
| Flutter 组件渲染／截图 | 被渲染组件在所记录状态、数据和视口中的结果 | Windows 窗口合成、系统 DPI／鼠标输入或用户最终接受 |
| Windows 实窗与交互 | 实际运行版本中的窗口、DPI、命中和覆盖合成 | 未查看页面／状态以及用户尚未确认的设计接受 |
| 用户视觉确认 | 用户查看的具体版本、页面和状态的接受结论 | 未包含在本次查看范围的其他入口或状态 |

历史材料中曾有的自动化通过、颜色 Alpha、参考图或旧 HTML 不能单独证明当前真实渲染符合主题；验收结论必须对应实际版本、页面／窗口、场景和验证方式。未执行或证据覆盖不足的项目保持 `UNVERIFIED`／`PENDING_USER`，不可由文档整理推定已验收。

## 本主题新增业务页面的组装指引

新增本主题页面时，先读取本文和 [PAGE_FEATURE_MAP.md](PAGE_FEATURE_MAP.md) 中该模块的确切入口。只需在对应业务页面中组装公共视觉包装与功能接口：在已存在的 `MoonThemeTokens`／`MoonSceneScope` 下复用 `BusinessVisual.page`、`BusinessVisual.card`、`BusinessVisual.panel` 或页面已有的 Moon 角色类；业务操作调用现有 Provider／Service。共享背景、应用框架、路由和窗口标题栏由上层提供，不在业务页中重复创建。

公共视觉适配见 `lib/ui/theme/business_visual.dart`；主题角色和透明度映射见 `lib/ui/theme/moon_theme.dart`；通用主题入口见 `lib/ui/theme/app_theme.dart`。添加入口时更新页面地图并按该图逐页检查主题包装、明暗／亮场景和弹层入口。页面自身不得新增重复状态源、业务接口、第二套导航或第二份背景控制。

新增第 2、3 套主题的流程和令牌槽位见 [THEME_SYSTEM_GUIDE.md](THEME_SYSTEM_GUIDE.md)。新主题可以更换自身 Token 与底图，但必须套用这套布局骨架；不得重建旧 Liquid／Optical 布局，也不得改写 Provider、Service、阅读手势或独立原生窗口协议来承载皮肤。

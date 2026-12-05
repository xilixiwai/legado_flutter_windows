# 主题系统扩展指南

本指南用于以后增加第 2、3 套视觉主题时复用现有实现。主题负责皮肤 Token 与底图；应用壳层、页面结构、Provider／Service 和功能行为保持共用。全应用页面入口见 [PAGE_FEATURE_MAP.md](PAGE_FEATURE_MAP.md)，当前唯一已定型骨架和视觉规则见 [MOON_HIDDEN_SEA.md](MOON_HIDDEN_SEA.md)。

## 给生图模型的底图版式契约

共享底图当前以 `lib/ui/theme/app_background_config.dart` 的 `AppBackgroundCatalog.fallback` 和 `assets/themes/moon_hidden_sea/backgrounds/moon_lake.png` 为依据：**16:9 横图、2048×1152 像素**，由 `lib/ui/theme/app_background.dart` 的 `AppThemeBackdrop` 全窗铺设。新主题可以更换画面内容和风格，但应提供相同基准画幅；实际桌面窗口比例会变化，必须兼容 `AppBackgroundFit.cover` 的边缘裁切。

生图提示词固定写入以下约束：

1. 只生成**纯场景底图**，不画侧栏、顶栏、搜索框、文字、图标、按钮、边框、卡片、浮窗、假 UI 或水印。UI 始终由 Flutter 共享骨架绘制。
2. 采用 16:9 横构图，基准输出 2048×1152；主体和关键地标放在画面中央偏右的安全构图区，保留四边可裁余量。不能把月亮、建筑、人物或地平线的语义焦点紧贴边缘；超宽、窄高及最大化裁切后仍须保留主体。
3. 左侧约 **20%** 保持低细节、低对比；这里会出现宽 184 DIP 的桌面侧栏，紧凑窗宽下是 72 DIP，且侧栏可收起。分界线约在内容高度中部，收起／展开按钮横跨边界；该区域不要布置易被边线或按钮截断的脸、字形般图案、明亮小焦点。
4. 顶部约 **8%** 使用平稳、不过亮的天空／水面留白；`MoonWindowLayout.captionHeight` 为 52 DIP，横跨标题、搜索和三个窗口控制按钮。标题栏透明显示底图，搜索框桌面态居中且最大宽 440 DIP；顶边避免高频纹理、亮边、强光点与细小地标。
5. 主内容区也需提供足量低频留白，避免在可能出现文字、表单、列表、玻璃卡片和阅读控件的位置堆叠高反差细节。背景通过玻璃实际透出时，控件下方图案不能造成读字干扰。
6. 输出应有足够明暗层次供场景前景 Token 适配；不能依赖一组永久白字或黑字覆盖全部图面。至少在最终目标颜色下检查主字、次字、图标、选中态和玻璃边缘，并在不同窗口比例、侧栏显隐及亮／暗场景下复核。

**坐标换算只用于生图排版，不是新增布局尺寸**：侧栏避让比例是近似构图安全带，最终边界仍由现有 DIP 布局决定。底图区域可能被 `cover` 裁掉，图中安全区必须比屏幕当前可视的实际控件区更宽。不得通过改变侧栏宽度、搜索栏位置或阅读内容布局来迁就生成图。

## 最小可替换 Token 槽位（14 组）

下表按视觉语义分组，槽位是抽象扩展边界；不是授权把每个旧常量直接复制成新主题默认值。值必须来自新主题设计，并通过页面地图逐项验收。实际主题入口和主要字段在 `lib/ui/theme/moon_theme.dart`、`lib/ui/theme/app_theme.dart`、`lib/ui/theme/business_visual.dart`、`lib/ui/theme/app_background.dart` 及 `lib/ui/theme/app_background_config.dart`。

| # | 可替换视觉槽位 | 当前真实承载类／字段 | 扩展约束 |
| ---: | --- | --- | --- |
| 1 | 背景资源与主题身份 | `AppVisualProfile.moonHiddenSea`；`AppThemeBackground.id`、`name`、`asset`、`width`、`height`；`AppBackgroundCatalog.manifestAsset` | 新主题只能登记自身资源和身份；不复制图片进单个页面或组件。现有 `AppVisualProfile.values` 仅包含月隐山海。 |
| 2 | 背景裁切、调色与回退 | `AppBackgroundConfig.backgroundId`、`userImagePath`、`fit`、`dim`；`AppBackgroundFit.cover`／`contain`／`fill`；`AppBackgroundImage.fallbackGradient` | 资源加载失败必须回退；适配方式不能改变窗口框架或页面布局。 |
| 3 | 外壳明暗映射 | `MoonThemeTokens.dark`；`AppTheme.light()`、`AppTheme.dark()`、`ThemeData.brightness` | 应用明暗是外壳状态；不得用它覆盖阅读配置的夜间状态。 |
| 4 | 亮／暗场景映射 | `MoonThemeTokens.lightScene`；`MoonSceneScope.needsTextBacking`；`MoonSceneScope.needsTextBackingOf(context)` | 亮场景适配前景和局部文字底托，不表示第二个应用明暗模式；根作用域判断依据在 `lib/main.dart`。 |
| 5 | 主／次字色与强调色 | `MoonThemeTokens.ink`、`muted`、`accent`、`onAccent`、`fallback`；`MoonReaderSettingsColors.ink`、`secondary`、`progress` | 同时适配暗场景、亮自选背景、深色／浅色应用壳层及禁用态。 |
| 6 | 玻璃表面与渐变 | `MoonThemeTokens.surface`、`glass`、`glassSelected`、`panel`、`shellGlass`、`textScrim`；`MoonReaderSettingsColors.surface`、`gradient`；各组件 `Moon*Colors.surface`／`panel` | 表面需真实透出同一底图；局部覆字处理与表面 Alpha 分开验证，不复制背景图。 |
| 7 | 玻璃透明度与持久化 | `UiAppearance.panelOpacity`、`defaultPanelOpacity`、`minPanelOpacity`、`maxPanelOpacity`；`MoonThemeTokens.panelOpacity`、`material(Color)`、`menuMaterial(Color)` | 应用玻璃只有一个调节源：`ReadConfigProvider._keyUiAppearance`（`app_ui_appearance_v1`）及 `setUiAppearance()`。设置页通过 `ReadConfigProvider` 调节并实时预览，禁止第二个共享滑块或另存相同值。 |
| 8 | 边缘、分隔线与焦点描边 | `MoonThemeTokens.edge`；`MoonReaderSettingsColors.edge`、`selectedEdge`；`MoonMainMenuColors.rowBorder`；`MoonReaderSettingsColors.focus` | 适配场景和控件边缘，焦点状态须清楚可见；不要用发光阴影替代焦点语义。 |
| 9 | 输入框、下拉和弹出菜单 | `MoonThemeTokens.field`、`glassField`、`menuSurface`、`dropdownField`；`MoonReaderSettingsColors.menuTop`、`menuBottom`、`menuInk`；`BusinessVisual.dropdownColor()` | 普通字段和展开菜单可有不同对比策略；菜单展开层文字与选中态单独核对。 |
| 10 | 选中、悬停、按下与高亮 | `MoonThemeTokens.selected`、`hover`、`highlight`；`MoonReaderSettingsColors.idle`、`hover`、`selected`、`selectedHover`、`check`；`MoonMainMenuColors.rowHover` | 状态不能只用色相差异；需核对鼠标、键盘、禁用、选中和高 DPI 下图标／文字。 |
| 11 | 阴影、局部承托及危险色 | `MoonThemeTokens.shadow`；`MoonReaderSettingsColors.group`；`MoonAppSettingsColors.danger`、`dangerFill`、`dangerEdge`；`MoonRuleSubColors.success`、`warning` | 只替换语义外观。透明区域不能靠大范围浓雾承托；危险与状态语义维持可辨。 |
| 12 | 组件角色映射 | `MoonAppSettingsColors`、`MoonMainMenuColors`、`MoonBookSourceManagerColors`、`MoonRuleSubColors`、`MoonBookSourceEditColors`、`MoonSubscriptionColors`、`MoonRssColors`、`MoonRssArticleColors`、`MoonReaderSettingsColors` | 为不同业务表面提供同一主题下的角色值；组件类不接管 Provider、持久化、路由或业务决策。 |
| 13 | 阅读外壳标题栏与窗口前景 | `MoonReaderWindowStyle.ink`、`MoonReaderWindowStyle.rawScene`；`MoonReaderWindowController`；`MoonWindowChrome` 的标题栏按钮与搜索前景 | 标题栏继承合适的场景前景；标题栏按钮、背景与正文纸色仍彼此解耦，保持拖动／窗口按钮命中行为。 |
| 14 | 正文阅读场景与纸面组合 | `moonReaderDisplayConfig(ReadConfig, {sceneImage, lightScene})`；`ReadConfig.backgroundColor`、`textColor`、`backgroundImagePath`、`backgroundImageOpacity`、`useAppBackground` | 这是独立阅读显示配置，不是共享玻璃 Token。新应用主题不得重置用户的全局／单书正文纸面与排版设置。 |

### 单一持久化控制源

`ReadConfigProvider` 的外壳暗色使用 `_keyAppDarkMode`（`app_dark_mode`）；应用底图配置使用 `_keyAppBackground`（`app_background_preferences_v1`）；共享玻璃透明度使用 `_keyUiAppearance`（`app_ui_appearance_v1`，其 JSON 内由 `UiAppearance.panelOpacity` 承载）。设置控件、`MoonSceneScope` 和 `MoonThemeTokens` 只读写这三项对应的既有状态，不另造页面局部偏好。

阅读纸面／正文文字走 `ReadConfigProvider` 的阅读配置键（如 `_keyBackgroundColor`、`_keyTextColor`、`_keyBackgroundImagePath`、`_keyBackgroundImageOpacity`、`_keyUseThemeBackground`）；新主题底图选择不能顺手覆盖这些值。独立原生悬浮窗由 `LyricsOverlayPreferences` 持有自己的窗口背景／字体／布局偏好，见 `lib/ui/reader/lyrics_overlay.dart` 和 `native/overlay_poc/main.cpp`；它不属于应用全局玻璃控制源。

## 新增第 N 套主题的标准流程

1. **生图**：遵循本指南的 16:9 纯场景版式契约，生成一张完整候选底图；确认安全留白和动态裁切，再纳入新主题自己的资源目录与清单。
2. **只替换皮肤**：在 `MoonThemeTokens`／公共组件角色映射的主题选择点接入新 Token 和资源。保持 `MoonFrame` 的 `Row` 布局、共享 `AppThemeBackdrop`、标题栏、统一路由及所有业务功能代码不变；不恢复 Liquid／Optical 布局。
3. **单控制源审计**：确认外壳深浅、底图、玻璃透明度、阅读纸面及原生浮窗分别仍使用已有唯一状态源和偏好键；新增主题不能建立重复设置或双滑块。
4. **先列状态真值表**：交叉列出应用浅／深壳层、亮／暗场景、主题底图／自选底图、玻璃透明度和正文独立纸面，再决定每种组合的前景、边缘与局部承托。
5. **按页面地图核对**：逐行走查 [PAGE_FEATURE_MAP.md](PAGE_FEATURE_MAP.md) 的全部页面、33 组弹窗／Sheet／抽屉／菜单覆盖和原生窗口。覆盖入口、空／载入／错误／选中／展开态、亮暗背景、窄窗、键盘与真实窗口输入；不以代表页截图外推全部页面通过。
6. **记录实际边界**：更新主题索引、主题令牌文档和页面地图；以代码分析、相关测试、Flutter 实际渲染、Windows 实窗与用户验收分别报告证据。未完成的逐页或原生状态保持未验证，不记为通过。

## 月隐山海主题下新增页面的标准流程

读取本指南所链接的 [MOON_HIDDEN_SEA.md](MOON_HIDDEN_SEA.md) 和页面地图中目标模块的源码入口；不通读无关业务页面。由上层提供的 `AppThemeBackdrop`、`MoonThemeTokens`／`MoonSceneScope`、窗口栏和路由不在新页面重复创建；页面用 `BusinessVisual` 和该模块既有 `Moon*Colors` 组装视觉，调用已存在的 Provider／Service。

有新的业务入口时把它补进页面地图。该页面是否需要设计预览按 [`AGENTS.md`](../../AGENTS.md) 的两类 UI 触发边界决定：从零新建页面先出设计图依据与 HTML 预览确认；既有页面局部修复直接实现并走实窗验收。功能接口和展示皮肤必须可分别替换、验证。

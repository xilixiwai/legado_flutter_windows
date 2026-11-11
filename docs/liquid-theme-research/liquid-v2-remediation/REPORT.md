# Liquid 主题视觉效果整改方案（诊断 + 样板，待确认）

2026-11-12。基线 master / ee015871 / 1.0.93+189。本轮为诊断与方案验证：产品代码零改动，样板与对比截图全部来自真实 Flutter 组件渲染（测试引擎 + 真实公共书架只读副本），证据在 `build/liquid-v2-20261112/`。等待用户确认后才正式实施。

## 一、现状为什么"感受不到 Liquid"（逐项诊断）

以真实渲染截图 + 像素差分测量为准，不是代码推断。

**1. 背景无任何水雾层（设计有、实现无）**：`_liquid()` 的 `scaffoldBackgroundColor` 是单色 `#E4EBEF/#0D1519`。第一阶段的"不使用 BackdropFilter、文字承载面不透明"边界被落实成了"没有任何背景层、没有任何透明度"，渐变、环境光、层次全部缺失。用户看到的只是一块蓝灰纯色。

**2. 卡片是纯平面（设计有、实现无）**：`BookCardSurface` = 不透明 `surface` 色 + 1px 边框，无顶部受光高光、无半透明、无边缘亮暗对；悬停仅换成几乎同色的 `hover` 并加 5px/8% 小阴影。`surface #F5F9FB` 与 `canvas #E4EBEF` 只差约 10 个 RGB 单位，卡片与底几乎融为一体。

**3. 色阶过弱（已实现但难以感知）**：canvas/navigation/surface/raised 四个表面相互差 3–10 RGB；悬停 `#E1EBF1` 与底 `#EBF1F4` 差值经实测仅 ~19/765，像素差分阈值 24 都抓不到。所有状态（悬停/选中/按下）视觉上趋同。

**4. 导航悬停遮挡（根因已定位并复现）**：
- Flutter M3 `NavigationBar`/`NavigationRail` 的目的地图标容器是 64×32；`_IndicatorInkWell` 悬停时按主题 `overlayColor` 绘制墨水高亮，`customBorder` 取主题 `indicatorShape`（现为主题里的 r10 圆角矩形）裁形。
- Liquid 主题的 `ink()` 给 hovered/pressed 返回**不透明**色（`#E1EBF1/#D4E3EB`）→ 悬停任何图标都会画出一块 **64×32 不透明胶囊**（像素差分实测：x 536–663 / y 87–150 @2×，即 64×32 逻辑像素，与选中指示器完全同位同形）。
- 悬停**已选中**图标时，这块不透明胶囊正好把水青色选中胶囊（`#D6EBF2` + 1px 边框）整体盖掉——用户看到的"圆形背景遮挡椭圆、底部 UI 显示不完整"即此。悬停未选中图标时也会画出一块灰色胶囊，与选中态形状相同、极易混淆。
- 另一独立问题：`NavigationDestination` 悬停弹出**黑色 Tooltip**（内容为标签文字，标签本身已可见），实测盖住书架卡片标题（截图 before-nav-hover-selected.png 顶部"书架"黑框）。Rail 悬停走 `primary@4%` 半透明，无遮挡但反馈过弱。

## 二、整改方案（书架样板已验证）

**背景（静态水雾，无 BackdropFilter、无动画）**：底渐变（浅 `#E9F1F5→#DCE7ED`，深 `#0C141B→#0F1C24`）+ 3–4 个大半径 radial 洗色（天光白 26%、冷水 `#4FA9C4` 10%、水光 `#62C9DE` 12%；深色 `#1D3D4F` 32%/`#153340` 30%/水光 10%）。全部静态绘制，成本为一次渐变 + 几个圆。样板截图：`build/liquid-v2-20261112/screens/proto-shelf-light.png` / `proto-shelf-dark.png`。

**玻璃书卡（可感知的磨砂）**：半透明白 56%（深色白 7%）叠在水雾背景上——背景渐变透过卡面，卡内亮度随位置轻微变化，这是"透"的感知来源；顶部 28% 受光渐变高光（白 45%/深 10%）+ 1px 受光顶边（白 75%/深 16%）+ 统一暗描边（`#7FA2B3` 40%/`#3E5866` 55%）构成边缘亮暗对；阴影 0 6 18 黑 12%（悬停 0 8 22 黑 17%）；悬停填白 68% 原位增强，选中 primary 14% tint + 2px primary 边。封面区保持不透明。合成面实测对比度：浅色标题 14.45:1、次级 5.68:1（合成 `#F3F7F9`）；深色标题 11.99:1、次级 6.96:1（`#1E2830`），全部 ≥4.5。

**导航与工具栏（浮层层次）**：底栏/侧栏背景改玻璃（浅白 52%、深 `#0F1B22` 62%），顶缘 1px 受光线；与背景形成明确浮层关系。

**交互状态统一**：悬停 = primary 8% 半透明洗色、按下 = 16%、选中 = selected 底 + primary 前景、禁用 60%，导航/卡片/控件同一语言。

**悬停遮挡修复（已渲染验证）**：
1. `navigationBarTheme.overlayColor` 由不透明 `ink()` 改为半透明 primary 洗色（hover 8%、pressed 16%）——选中胶囊不再被盖，悬停反馈仍在（对比图 `compare-nav-selected.png`：上=现状胶囊被灰块盖掉，下=修复后胶囊完整保留）。
2. `NavigationDestination(tooltip: '')` 官方禁用悬停黑框，内容不再被盖。
3. Rail 悬停维持原生半透明（无遮挡），正式实施时统一到同一洗色令牌；指示器去掉 1px 边框侧（更干净的胶囊）。
4. 布局零改动、不删悬停效果、无动画，宽窄窗/浅深均已渲染。

## 三、自动化验证与边界

- 现状复现：真实应用组件 + 真实书架副本渲染 6 张（导航悬停选中/未选中/无悬停、rail 两态、卡片放大），测试引擎全部通过。
- 样板渲染：浅/深书架全窗 2 张 + 卡片悬停放大 2 张 + 底导航 idle/悬停 4 张 + rail 2 张，全部通过；对比图 3 张。
- 仍需用户实机验收：真实 Windows 窗口下水雾背景的整体观感、150% DPI 与文字缩放下的材质密度、封面图上文字条的实际观感、长时间阅读是否干扰。测试引擎渲染无法覆盖原生标题栏、窗口合成器阴影与真实光标动画，这些留待正式实施后的 Release 实机确认。
- 样板封面取自本机真实缓存封面，标题为"样例书名 N"占位，不是真实书目数据。

## 四、正式实施范围（确认后执行）

改动预计集中在：`lib/ui/theme/app_theme.dart`（overlayColor 半透明化、tooltip 禁用、玻璃令牌）、`lib/ui/bookshelf/book_card_surface.dart`（玻璃卡材质）、书架页背景接入、`lib/main.dart` 导航 destination tooltip 参数。递增版本/build，全量测试 + 分析 + Release 构建，白名单提交推送，dist 不动。静水书房 B 与正文阅读不受影响。

## 五、证据索引

`build/liquid-v2-20261112/screens/`：
- 现状：before-nav-hover-selected / before-nav-hover-unselected / before-nav-idle / before-rail-hover-×2 / before-card-hover-zoom
- 样板：proto-shelf-light / proto-shelf-dark / proto-card-hover-zoom / proto-card-dark-hover-zoom / proto-nav-idle / proto-nav-hover-selected / proto-nav-hover-unselected / proto-nav-dark-hover-selected / proto-rail-hover-×2
- 对比：compare-nav-selected / compare-nav-unselected / compare-card-material
- 证据：prototype-evidence.json（令牌表 + 合成色对比度）

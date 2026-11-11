# 流光 Liquid · 独立主题第一阶段实施验收

2026-11-12，版本 **1.0.93+189**。在已认可的静水书房 B（1.0.92+188）基础上新增真正独立的 Liquid 主题，等待用户实际验收。

## 本轮实现

**主题类型与持久化**：`AppVisualProfile` 新增 `liquid`（流光 Liquid），与既有三种外观并列 selectable；持久化沿用 `app_visual_profile` 键（按名解析），无法识别、缺失或损坏的值一律回退静水书房 B，不写入、不抛错。已有用户保持当前外观不自动切换；新安装默认 B；两套主题共享 `app_dark_mode` 明暗状态，切换主题不改变浅深模式。

**Liquid 视觉规范（独立设计，非 B 改色）**：
- 浅色：水雾底 `#E4EBEF` → 玻璃导航 `#EBF1F4` → 磨砂内容面 `#F5F9FB` → 抬升 `#E9F1F5`，水青主色 `#0B6E8F`，选中底 `#D6EBF2`。
- 深色：深水夜底 `#0D1519` → `#122028` → `#17242B` → `#1F2F37`，亮水主色 `#62C9DE` 配深字 `#062630`，选中底 `#103A46`。
- 液态几何：书卡圆角 10、控件 8、菜单 10、对话框/底部面板 14（B 为 6/6/8/12）；布局令牌 navigationWidth 148、pagePadding 20、bookGridGap 14、书架列数公式不变，信息密度与 B 一致。
- 材质边界：导航、卡片、输入、按钮、开关、复选、单选、Chip、列表、弹窗、底部面板、菜单、提示、滚动条共用同一套水色材质；所有文字承载面保持不透明，不使用 BackdropFilter 模糊、渐变动效或持续动画，密集列表绘制成本与 B 相当。

**接入范围**：主窗口（NavigationRail/NavigationBar/抽屉）、书架（卡片、工具条、多选、右键面板、列表视图）、通用控件经组件主题自动换肤；设置页「应用外观」入口列出四种外观并显示当前方案与明暗（修复此前残缺副标题）。

**首帧预载**：`main()` 在 `runApp` 前预读外观三键快照，Provider 构造即持持久化外观；启动与切库等待页（`_DatabaseSwitchingApp`）复用同一快照，消除"按默认外观渲染一帧再跳变"。

**备份补齐**：settings 白名单新增 `app_dark_mode`、`book_cfg_`（单书排版配置）、`bookshelf_`（视图/列数/排序偏好）；修复字符串列表恢复丢失——`config_bg_image_presets` 此前能导出但恢复时被静默丢弃，现完整往返。设置仍为全局 SharedPreferences，跨公共/私密资料库一致；背景图仅备份路径引用，不打包文件本体。

**正文独立**：阅读正文排版、翻页、分页、纸色、背景图、单书配置完全不变；`night_mode` 与外壳明暗继续分离。

## 验证与边界

- 改动文件与新增测试严格分析 0 问题；全量测试 1545 通过、21 按环境跳过、0 失败（同一环境同一时刻基线代码为 1529 通过 / 21 跳过，差值恰为本次新增 16 项测试；跳过均为本机环境门控，与改动无关——含跳过的三个文件单独运行时 0 跳过）。含版本一致性、既有主题回归、外观持久化、备份往返、导航缓存、书架交互。
- 对比度证据 `contrast-check.json`（由真实 `AppTheme` 计算）：浅色 onSurface≥12.9:1、次级文字≥5.8:1、primary 5.4:1、轮廓≥5.4:1、错误对≥5.6:1；深色 onSurface≥12.7:1、次级≥7.4:1、primary 8.3:1、onPrimary 8.2:1。目标≥4.5（文字）/≥3（控件边界）全部达标。
- 渲染矩阵：产品组件 + 真实公共书架副本的 Flutter 测试引擎渲染，Liquid 浅/深 × 宽窗/窄窗/列表视图/悬停/右键面板/多选/删除弹窗/150%DPI+125%文字缩放共 11 张；静水书房 B 基线宽窗 2 张对照（本轮未改 B 的钉色断言全过）。
- 业务状态保留：widget 测试断言切换 Liquid 后输入内容、滚动位置保留，Element/State 不重建（MaterialApp 经 AnimatedTheme 200ms 过渡换肤）；切换主题不改变 `app_dark_mode`、`night_mode` 与全局正文配置对象。
- 单元测试覆盖：liquid 持久化与重启恢复、无法识别值回退、预载快照（含异常回退）、备份新键往返、StringList 恢复、清空数据覆盖新键。

## 已知边界与未接入区域（记录，不混用不自知）

以下区域在 Liquid 下继承通用控件主题可用，但尚未做 Liquid 视觉深化或仍有局部硬编码色，留待后续阶段：
- 书籍详情、发现/搜索、书源管理、订阅/RSS、目录/书签/书内搜索、阅读设置面板与选区条：继承通用控件为主，另有固定浅底、固定蓝色等局部样式（见 `INDEPENDENT_THEME_PLAN.md` 覆盖表）。
- 分组管理、批量换源等页面的 `Colors.grey/blue` 硬编码；设置页分区标题 `grey[600]`、正文主题选中 `blue[50]` 等既有局部色。
- 系统标题栏、文件选择器、原生浮窗、网页 CSS、漫画/视频画布不在本阶段范围。
- 清空数据的语义变化：现在同时清空单书配置与书架偏好键（与其"清空所有设置"语义一致，如实记录）。
- 预载快照仅含外观三键，其余配置仍异步加载；快照解析失败回退默认外观。
- 无液体切换动画、无声音功能；正式 dist 与 BAT 未更新。

## 截图来源

以下"静水书房 B 基线"与"流光 Liquid"全部是产品组件 + 真实公共书架只读副本的 Flutter 测试引擎渲染，系统中文字采用本机字体，**不是 HTML 原型，也不是 Release 窗口截图**。原始 PNG 与对比度 JSON 在 `build/liquid-theme-phase1-20261112/screens/`。

![Liquid 浅色宽窗](images/liquid-wide-light.png)
![Liquid 深色宽窗](images/liquid-wide-dark.png)
![Liquid 浅色窄窗](images/liquid-narrow-light.png)
![Liquid 深色窄窗](images/liquid-narrow-dark.png)
![Liquid 列表视图](images/liquid-list-light.png)
![Liquid 悬停](images/liquid-hover.png)
![Liquid 右键面板](images/liquid-actions.png)
![Liquid 多选](images/liquid-selected.png)
![Liquid 深色右键面板](images/liquid-dark-actions.png)
![Liquid 深色删除弹窗（测试已取消）](images/liquid-dark-dialog.png)
![Liquid 150%DPI+125%文字](images/liquid-dpi150-text125.png)
![静水书房 B 基线浅色（对照，未改）](images/quiet-wide-light.png)
![静水书房 B 基线深色（对照，未改）](images/quiet-wide-dark.png)

请确认 Liquid 浅/深的水色风格、对比度、信息密度、切换行为与备份范围是否符合预期；本轮到此停止，不进入其他页面改造，不更新正式发布目录。

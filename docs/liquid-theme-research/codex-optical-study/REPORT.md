# 光汐 · Codex + GPT-6 独立 Liquid 样板

2026-11-13。共同基线 `1.0.96+192 / 0e7f6a14`；独立分支 `codex/liquid-optical-study`，样板构建 `1.0.97+193`。本轮等待视觉比较，不合并、不发布。

以“同一片水光中的薄玻璃物件”为整体语言：大尺度静态弯曲折光贯穿背景，浮动导航、工具栏与书卡共享受光方向；搜索框低一层，选中控件更实，环境层最透。正常书架尺寸仍能看到水光轮廓与悬浮导航，而非只在卡片放大后辨认材质。

书卡重新分为清晰封面、5px 空气缝、独立信息区。封面不铺膜、不参与文字背景合成；信息区只透环境颜色，避免图案干扰。单条渐变边缘与一层软投影构成薄托框；悬停上移 3px、加强边光，多选以色边和勾选表达，封面不染色。仅导航/工具栏两处模糊，无逐卡模糊，无持续动画、声音或新依赖。

下列整页来自同一 Windows Release 样板的原生画面导出：三方案均为同一外框 1280×870、150% DPI，实际书架区 1265⅓×794⅔ logical、1898×1192 pixels。11 本真实书目及封面字节完全相同；比较栏在导出范围外。

![浅色完整书架](screens/codex-light-native.jpg)
![深色完整书架](screens/codex-dark-native.jpg)

[浅色书卡原图](screens/codex-light-card.png) · [深色书卡原图](screens/codex-dark-card.png) · [浅色悬停](screens/codex-light-hover.png) · [深色悬停](screens/codex-dark-hover.png)

[浅色多选局部](screens/codex-light-states.png) · [深色多选局部](screens/codex-dark-states.png) · [浅色多选整页](screens/codex-light-selection-native.jpg) · [深色多选整页](screens/codex-dark-selection-native.jpg)

同条件比较，顺序 GLM / DeepSeek / 光汐：

![浅色对照](screens/compare-light.jpg)
![深色对照](screens/compare-dark.jpg)

[浅色三方案悬停/多选](screens/compare-states-light.jpg) · [深色三方案悬停/多选](screens/compare-states-dark.jpg)。局部来自真实 Flutter 测试引擎 1280×800@2x，PNG 保留原像素；GLM 悬停传入原绘制器状态，另两套由鼠标事件触发。旧方案冻结自既有组件/渲染器，并非旧二进制实窗截图；GLM 搜索/筛选保留原绘制适配器。

目检：封面无覆膜，书名/作者与图案分离，单边缘较轻，浅深环境层次连贯。代价是信息区占用更多高度；封面保持比例并裁切，低分辨率原图没有被增强。部分 EPUB 原有标题/作者解析不完整，本轮忠实保留。

验证：严格分析 0 问题；7 项新组件测试、34 张渲染矩阵通过；全量 1575 通过/21 环境跳过；隔离 Windows Release 构建成功。全量初跑 LF 夹具有两项既有 TXT 失败；恢复与原 Windows 基线相同的 CRLF 后通过，未改解析器、文字或断言，此换行敏感性仍存在。另测 640px、150% DPI、125%文字、坏图/缺图、500 本惰性滚动与重复挂载。

工作树为主目录下 `build/codex-liquid-study`。501 个保护文件、主分支/HEAD/状态均未变；正式 Release、BAT、dist、数据库和用户偏好保持。专用入口无数据库连接；搜索/筛选/排序/选择只在内存工作。实窗前台被占用且检测到用户输入，已停止桌面输入，不声称人工交互验收完成。本轮只交付独立分支样板，运行方法见 `tool/liquid_study/README.md`。

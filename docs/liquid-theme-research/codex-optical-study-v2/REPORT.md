# 光汐 V2 · 视觉校准与运行验收

2026-11-13；`1.0.98+194`。从 V1 `fff580e / 1.0.97+193` 继续，分支 `codex/liquid-optical-study`，工作树 `build/codex-liquid-study`。本轮只交付隔离样板，等待用户验收，不合并、不发布。

保留水光背景、内缩导航、薄玻璃托框、清晰封面及下方独立信息区。浅色减弱右侧折光与底部回弧，让轮廓渐入水色；没有删除全部装饰或增加光效。边缘亮度和单层投影略收敛，托框宽度、圆角、书卡密度和封面处理保持。目检整页仍能辨认水光与悬浮关系，封面优先级更稳定；长期视觉疲劳尚需用户持续使用判断。

深色单独校准深水底色、左上蓝光与右侧青光，降低边缘和强调色刺激；较亮的导航/托框承接环境，信息区使用更稳定的深蓝表面，避免文字区随背景过亮。不要求全区域透明，也没有整体反色。封面无膜、无模糊，书名和作者不与图案混合。

以下是隔离 Windows Release 原生导出，外框1280×870、150%DPI，书架实际1265⅓×794⅔ logical、1898×1192 pixels；底部比较栏不在导出范围。真实11本书及封面字节与V1相同。

![浅色完整书架](screens/codex-light-native.jpg)
![深色完整书架](screens/codex-dark-native.jpg)

V1/V2同条件组件对照：1280×800 logical、DPR2、文字100%，左V1右V2。旧图按原SHA校验冻结；对照只等比缩小和加标签，原尺寸图同时保留。

![浅色前后](screens/before-after-light-shelf.jpg)
![深色前后](screens/before-after-dark-shelf.jpg)

| 检查项 | 浅色 | 深色 |
|---|---|---|
| 书卡原像素 | [局部](screens/codex-light-card.png) | [局部](screens/codex-dark-card.png) |
| 导航原像素 | [导航](screens/codex-light-navigation.png) | [导航](screens/codex-dark-navigation.png) |
| 悬停 / 多选 | [悬停](screens/codex-light-hover.png) · [多选](screens/codex-light-states.png) | [悬停](screens/codex-dark-hover.png) · [多选](screens/codex-dark-states.png) |
| 640px窄窗 | [整页](screens/codex-light-narrow.jpg) | [整页](screens/codex-dark-narrow.jpg) |
| 150%DPI+125%文字 | [宽窗](screens/codex-light-dpi150-text125.jpg) · [窄窗](screens/codex-light-narrow-dpi150-text125.jpg) | [宽窗](screens/codex-dark-dpi150-text125.jpg) · [窄窗](screens/codex-dark-narrow-dpi150-text125.jpg) |
| 缩放前后对照 | [V1/V2](screens/before-after-light-narrow-dpi150-text125.jpg) | [V1/V2](screens/before-after-dark-narrow-dpi150-text125.jpg) |

适配检查发现V1排序按钮在26px固定行内裁字：改为随文字缩放的36px行，压缩下方空隙，100%文字时书卡起点与密度不变。长作者新增完整提示，标题仍为两行省略。浅深、窄窗、125%字、滚动及状态目检无溢出；500本仅用合成负载测试惰性构建，截图未复制书籍凑数。原封面分辨率、BoxFit.cover既有裁切与EPUB导入元数据问题保留。

验证：专项含版本11项通过；全量1578通过/21环境跳过；严格分析lib、样板工具及测试0问题；渲染矩阵44图通过。文字合成边界断言标题≥7、辅助≥4.5；不以此代替目检。全量沿用原Windows CRLF夹具，既有LF敏感性未修。隔离Release构建39.1秒成功，两处EXE版本均1.0.98+194；启动、12张原生画面导出成功，stderr为空。GLM/DeepSeek的20张组件对照与V1逐字节相同。

实窗限时5分钟：已看到真实书架，构图与组件一致；首个明暗按钮操作因工具缓存索引失效未执行，刷新后前台被其他窗口占用，随即停止输入，清理本轮隔离进程。**实窗按钮切换、拖动缩窗、搜索/筛选/排序/多选/键盘/悬停、持续滚动、正常退出重启仍待人工验收**。125%文字为Flutter测试环境模拟，未改系统设置。自动导出切换不等同人工按钮验收；样板内存功能测试不等同正式业务接入验收。

文件：材质/背景/样板书卡与书架、独立颜色与布局令牌、版本两处；相关测试、渲染/打包/保护工具、README、CHANGELOG、WORK_LOG及本报告/图片。完整清单与验证见[evidence/validation.json](evidence/validation.json)。501个保护文件、主工作区分支/HEAD/status均未变；正式Release/BAT/dist、真实数据库和偏好未动。无依赖、正文/分页/业务改动。原始图与日志在`build/liquid-study-v2/`，提交、推送及Bundle恢复终态见该目录`evidence/git-delivery.json`。V1报告及历史方案保留。

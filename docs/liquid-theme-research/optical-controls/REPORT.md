# 光汐控件遗漏与搜索栏对齐

开发版 **1.0.102+198**，沿用隔离分支 codex/liquid-optical-study，起点 c9605027。本轮完成下述修复，等待用户验收。

## 实际结果

1. 用户确认目标是**编辑订阅源弹窗**。上轮主要验证添加表单和小说书源编辑，未覆盖订阅编辑及下拉展开路径。本轮从真实编辑入口取证：URL 已继承业务输入主题，浅色默认、悬停、焦点均为轻浅填充；浅深6组前后图完全相同，未复现深蓝底。保留现状，不宣称修复了未复现问题。URL 编辑时原本只读，本轮未改变它。
2. 文章样式的 DropdownButtonFormField 展开后走独立路由，默认使用 canvasColor，不会继承输入框填充或 PopupMenuTheme。仅光汐浅色显式复用既有业务菜单颜色、圆角与轻影；同根因书源类型选择器同步接入。闭合输入框、选项/保存行为未改。深色菜单10组前后完全相同。
3. 原发现页左右16且输入框让位独立搜索按钮，书源页左右8并独占一行。新增小型共享搜索边界组件，统一响应式左右16；发现搜索按钮纳入输入栏末端，原点击、回车、清除及书源实时筛选回调保留。无固定宽度。正常窗口两框均1004×48，窄窗125%均502×48，左右位置一致。

## 真实 Flutter 对照

生产组件＋内存DAO及同一组合成数据，同字体；正常1280×800/100%，窄640×720/125%，均DPR1.5。前后完整页面图，未用HTML或重绘控件。

- URL：[浅色默认/焦点](../../../build/optical-controls/evidence/url-light.png)、[深色默认/焦点](../../../build/optical-controls/evidence/url-dark.png)。悬停原图见下述清单。
- 文章样式：[浅色展开前后](../../../build/optical-controls/evidence/article-menu-light.png)、[收起/悬停/选中](../../../build/optical-controls/evidence/article-states-light.png)、[深色展开前后](../../../build/optical-controls/evidence/article-menu-dark.png)。
- 搜索：[浅色正常窗](../../../build/optical-controls/evidence/search-light.png)、[深色正常窗](../../../build/optical-controls/evidence/search-dark.png)、[浅色窄窗125%](../../../build/optical-controls/evidence/search-light-narrow125.png)、[深色窄窗125%](../../../build/optical-controls/evidence/search-dark-narrow125.png)。

全部248组差分及尺寸：[comparison.json](../../../build/optical-controls/evidence/comparison.json)。旧四主题168组中167组完全一致；余图底部14像素、最大单通道1级差异，未发现视觉回归。原始图与清单在 build/optical-business/material-control-before/、material-control-after/。

## 验证与入口

- 专项26通过；全量1612通过、21按环境跳过；dart analyze lib --fatal-infos 0问题。覆盖五主题浅深的URL只读、样式选择/保存及640/1280/1600宽×100/125%搜索布局。
- 独立 Windows Release 构建通过，EXE两处版本一致。首次MSB8066构建失败保留日志，重跑成功。沙箱EXE生产API保存、退出、新进程恢复通过，24项阅读字段不变。真人桌面输入待验收。
- 验收入口：tool/optical_controls/run_development.ps1；产物：build/optical-controls/native-release/legado_windows.exe。脚本使用专用合成数据库和偏好；需回到浅色可加 -ResetAppearance。不要从主工作目录直接运行此EXE。
- 501保护文件及主区Git状态不变。主Release、BAT、dist、真实数据库/偏好、书架V1及阅读配置未改。提交/推送/Bundle终态见 build/optical-controls/evidence/git-delivery.json。

已知事项：URL深蓝底当前未复现；另发现既有订阅保存会重置未携带的 lastUpdateTime，本轮未改业务，留待独立处理。本轮完成即停止，不进入下一批页面。

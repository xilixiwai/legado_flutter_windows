# EPUB 内部链接目标反馈 — 1.0.76+172

日期：2026-11-06。基线：master `66c245161fb2a8a1277ffed4d56c82607ad6d21b`，1.0.75+171。本次保留此前 A7/A8 提交，未修改 EPUB 解析器或 `.html` → `.xhtml` 兼容回退。

## 已证实的原因与修改

`ReadView._handleTapUp` 从正文字符取得 linkTarget，经 `ReadPage._handleEpubLinkTap`、`_findEpubAnchorPage` 定位，再由 `_jumpToEpubAnchorPage` 更新页码。同页目标仍设置相同页码，没有目标级反馈。原 TextPage 只有 anchorIds，绘制器无法知道锚点对应哪一行。

- `page_entities/text_page.dart`：保留锚点所属段落首行映射，复用 EpubAnchorMarker 的现有匹配规则；copyWith 同步保留映射。
- `provider/chapter_provider.dart`：在原分页循环放置段落首行时记录映射，不修改分页、文本偏移和段落样式。
- `read_page.dart`：成功定位后启用约 2 秒反馈；新点击先清除旧反馈并重置计时，失败不显示成功反馈。复用章节加载代次，并增加仅供内部链接使用的请求序号，避免旧查找覆盖新点击或已经变化的阅读位置。
- `read_view.dart`：将反馈通知接入已有直接绘制、连续滚动和翻页动画。当前逻辑页目标首行已经在视口内时保持滚动偏移；裁出视口时仅恢复到可见。跨逻辑页/章节继续原跳转。
- `painter/text_page_painter.dart`：在目标段落的本页可见部分绘制半透明橙色背景，保留正常文本、搜索、选区和朗读绘制。到期只局部重绘，不重新分页。

仅增加一个锚点首行 Map、一个 ValueNotifier、一个 Timer 和内部链接请求序号；未增加依赖或通用框架。原 EPUB、缓存格式、数据库结构、阅读进度规则和其他审计项不变。

## 验证证据

新增 12 项可重复测试：`test/reader/epub_link_feedback_test.dart` 6 项完整 ReadPage 测试，`test/reader/epub_link_highlight_paint_test.dart` 6 项绘制/滚动测试。

覆盖当前页短注、同章其他页、跨章参考及 name 返回、连续不同/相同目标、失败不高亮、两秒清除、退出清理、旧请求迟到、当前页上下边界裁出、可见目标不移动、短段/多行段仅目标着色、搜索存在时清除前后像素一致、翻页动画中清除。

- 针对性：158 项通过，含原有 EPUB 解析/回退/图片/标记/归档、阅读器绘制/分页/手势、版本测试及 1 项本机实书探针。
- 全量：1339 通过、5 跳过，最大并发 2。跳过为 3 项需 RUN_LIVE_SOURCE_TESTS 的外部书源、1 项需 LEGADO_PERF 的性能基准、1 项需 LEGADO_WEB_SERVICE_URL 的服务测试。
- `dart analyze lib --fatal-infos`：0 issue。
- 主工作区 Windows Release：成功，68.6 秒，EXE FileVersion 1.0.76+172。
- 测试副本与主工作区 514 个源码、测试、Windows/第三方及构建配置文件 SHA256 一致。

真实《大数据时代》只读解析，原文件 SHA256 `98fb6c011cb114a0dfd5910276322f4b982cca55490e05c333756832531d8799`。26 章、197 个内部链接全部定位到有效目标行；`OEBPS/Text/part0023.xhtml#m1` 的真实脚注段落经本机中文字体渲染，高亮图像改变、清除后 PNG 与原图逐字节一致。原书没有复制进测试目录或修改，生成缓存只在隔离副本。实书探针及图片不纳入 Git，位于 `build/epub-feedback-qa/`。

首轮测试遇到首帧延迟重排及 fake_async 冻结未完成 IO 的测试收尾问题；修正为等待布局和预加载完成、泵送 IO 回调后持久化隔离进度。产品代码没有因此扩展到关闭或字数预加载功能。最终结果以 `targeted.log`、`full-tests.log`、`analyze.log` 为准。

## 候选产物

使用已修复 A7/A8 的原发布脚本，明确指定 `-OutputDir build/candidate`。ZIP CRC 检查、实际解压、35 个文件与 Release/随包文档逐字节比对通过；保留浮窗伴生程序、DLL、Flutter JSON 资源，不包含数据库、临时进度、书籍缓存和日志。

- ZIP：`build/candidate/legado-windows-1.0.76-172-x64.zip`
- 大小：20,242,271 字节。
- SHA256：`15cac8537a5aeb203077a84a394560051bc18102c6870ccf0bff17a99af61a8b`
- 清单：`build/candidate/legado-windows-1.0.76-172-x64.manifest.txt`
- Release EXE：167,936 字节，SHA256 `c43fbeb06f9891229ef74ae404b74a9a4490b0d62572b5376ef4ceaadc537115`。
- `data/app.so`：15,336,336 字节，SHA256 `3b6852324f73c497f76ad7c624f64046a05f4c76e9f9fc9f8f592477865d2540`。
- 构建源码对应基线 66c2451 加本次白名单修改；最终提交 ID 和一次普通推送结果见交付回复与本地 `build/epub-feedback-qa/evidence/` Git 记录。

## 保护与待验收

418 个原有用户文件（含数据库、缓存、进度、日志、偏好、原书、dist 和 9 个未跟踪文件）建立哈希保护清单。测试使用内存数据库、模拟偏好和隔离路径。正式 dist 不覆盖，原 BAT 不修改，未生成正式发布标签。

自动测试已证实目标定位、反馈状态、视口处理和绘制恢复。尚未完成本次候选的真人鼠标操作、不同 DPI/背景下观感、连续阅读或 TTS 真机回归；不能以 widget 测试替代这些验收。为保护真实偏好和阅读进度，本轮没有启动阅读器或浮窗。用户可验收同页脚注高亮、跨章返回、连续点击，以及两秒后的恢复效果。

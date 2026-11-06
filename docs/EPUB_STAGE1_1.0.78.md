# EPUB 第一阶段交付记录（1.0.78+174）

日期：2026-11-06。源码基线 master / `177efefc54a02aaf6c08499f65f92b43799ec1c2`。
本版只作隔离验证，未部署日常阅读器，未升级真实缓存/目录/书签。

## 实现

- `epub_document_context.dart`：完整 html/body 原树、祖先属性、节点顺序与 id/name 索引；TOC 使用节点半开范围，范围外祖先不重复输出 anchor，错误边界明确失败。
- `epub_style_resolver.dart`：每文档独立加载 link/style/import，保留来源与声明顺序；复用 csslib AST，匹配元素/通配符/class/id/复合/后代/子代/有限属性及 root/first/last/only-child/empty；逐属性比较 important、inline、specificity 元组和 source order，计算继承/initial/unset。
- `epub_parser.dart`：原树范围遍历接现有对齐 marker，行内 span 不控制父块；复用 LocalBookResult.fullContent。未拆分持久化服务，隔离 cwd 已足以验证。cacheVersion 仍为11，不触发旧库升级；这不代表新旧缓存可混用。
- csslib 固定1.0.2，仅传递→直接依赖标记变化，其余锁定版本一致。使用公开API、不复制源码；本机许可证为 Dart authors BSD-3-Clause，Flutter构建的依赖许可证聚合沿用原机制。
- Service、PageProvider、Painter、配置、DB、链接html/xhtml回退和浮窗均未改。

## 验证与证据

独立根：`build/epub-stage1-qa`。测试 cwd=workspace；APPDATA、LOCALAPPDATA、USERPROFILE、TEMP/TMP均在该根。真实书先复制到inputs；输出路径在解析前/后核对，ZIP条目逐项核对无越界。DB为NativeDatabase.memory，配置直接传ReadConfig。专用链路不启动应用或ReadPage；全量中的既有widget测试仅使用隔离mock/测试数据。

四书共129章，1824页（固定19号、1.6行距、650×650；测试直接分页缓存，不等同日常ReadPage预处理后的页数）。TXT/meta、DB目录往返、图片解码、Painter均可贯通；《大数据时代》197/197目标命中章节及非空目标行。body.calibre→正文justify来源为OEBPS/Styles/stylesheet.css，零基24章59条justify、1条center，另1条为原目录标题。

精确基线parser仅在隔离probe复用，用同一资源路径比较，未复制历史正文投影或写迁移：

| 样本 | 章节 | 相同资源路径下缓存字符数（旧→新） | 坐标差异 |
| --- | --- | --- | --- |
| 大数据时代 | 26 | 237455→241109 | 1218个left→justify；25章范围、23章页offset变化 |
| 框架思维 | 70 | 324371→324371 | 无 |
| 创新者的窘境 | 19 | 223920→223920 | 无；与旧报告的51字符差异为图片路径长度 |
| 生成式人工智能基础与实战 | 14 | 341782→341284 | 248个center→left、2个right→left；13章范围、12章页offset变化 |

四书去掉对齐marker后逐字符相同，章节身份/顺序相同；同配置下页数及逐页文字也相同。不能据此保证旧offset书签兼容。

详细材料：`evidence/stage1-pipeline.log`、`book-0..3.json`、`coordinate-comparison.json`、`style-trace.json`、`body-justify.png`；测试/分析/构建日志同目录。真实样本未加入Git。

最终全量：1387通过、5项按环境跳过（包含版本同步与既有TXT/在线阅读回归）；新增DOM 3项、CSS 32项、隔离链路5项。静态分析lib及新增测试0 issue。最终Windows Release在隔离workspace增量构建成功（60.9秒），未启动产物，未构建候选ZIP。代码/测试与副本输入一致性、474个保护文件和9个原未跟踪文件复核见`evidence/final-protection.json`；一次普通推送与Bundle结果另记`evidence/git-delivery.json`，不把编译通过等同人工验收。

实现提交：`209fcee5da4578e719d6a78e50a66655155cfdf9`。唯一一次普通推送失败：SSH被Gitee关闭，同时原钩子报告1385通过/5跳过/2失败；未重试。两项失败均是既有TXT测试，隔离clone把sample_chapters.txt从95个CRLF转成LF；仅恢复该副本的原样本字节后14项TXT测试全部通过，产品TXT代码和样本未改。行尾敏感性留待独立任务，不把钩子报告写成成功。两次审批中的第一次在执行前超时，网络推送实际只有一次。最新book JSON来自该隔离push副本；精确旧/新同路径比较以coordinate-comparison.json为准。

## 未放行事项

《生成式人工智能基础与实战》原CSS把部分span设为display:block（如stylesheet.css的.calibre5/.calibre8），再声明center；现有转换器仅按标签识别块。本轮正确停止把普通行内对齐套到父块，却仍无法传递CSS块身份，导致这些作者对齐回退。已停止该书排版验收，不扩展display布局，不将“测试运行通过”表述为全书格式正确。

RTL/竖排、复杂媒体、命名空间/复杂伪类/转义选择器、非UTF8样式、CSS display布局与后续字体/标题/粗斜等未实现。未知条件拒绝且记诊断；CSS语法出错时保守拒绝该来源。中文无空格两端字距仍受原Painter限制。

因此基础解析与隔离验证可审阅，**全部真实书排版验收及旧库上线尚未达到**。不生成候选ZIP，不更新主目录Release/dist，不自动修复或迁移历史坐标；是否支持有限display块身份须另行批准。

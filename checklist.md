# Legado-Windows 移植方案完整性检查清单

## 项目结构
- [x] 确认源码目录结构已完整分析 (1200+ Kotlin 文件)
- [x] 确认目标目录 legado-windows 为空，从零开始
- [x] Flutter 项目脚手架结构已设计完成 (约 80+ 文件)

## 数据库层
- [x] Room 数据库 schema v75 已完整分析 (20 个表 + 1 个视图)
- [x] 所有 21 个 Entity 字段已逐一对标
- [x] 所有 21 个 DAO 接口已分析
- [x] drift Table 定义方案已给出 (含示例代码)
- [x] 外键关系已记录 (chapters→books, searchBooks→book_sources)
- [x] 默认数据初始化逻辑已规划 (6 个默认分组)

## 解析引擎
- [x] AnalyzeRule 规则调度机制已分析 (5 种模式: CSS/XPath/JSONPath/Regex/JS)
- [x] RuleAnalyzer 规则切分算法已理解 (平衡组方式)
- [x] 链式规则 (@)、组合规则 (&&/||/%%)、正则替换 (##) 语法已记录
- [x] 变量操作 (@put/@get) 和内嵌 JS ({{}}) 机制已记录
- [x] JS 引擎 (Rhino) 集成方式已分析
- [x] JsExtensions **完整**方法清单已列出 (**99 个非 deprecated 方法**，含 13 类: HTTP/编解码/加解密/文件/压缩/TTF/调试等)
- [x] Dart 替代方案已确定 (html + xpath_selector + json_path + flutter_js + webview_windows)
- [x] CSS 选择器 **Jsoup 扩展伪类**已分析 (:has/:contains/:matches 需自定义实现，package:html 只覆盖 60%)
- [x] 索引过滤系统已分析 ([-1]/[0:3]/[0:10:2] + .xxx/!xxx 两种语法)
- [x] QueryTTF 字体反爬虫 **完整实现方案**已确定 (7 个 TTF 表解析，ByteData 替代 ByteBuffer)
- [x] WebView 集成方案已确定 (webview_windows 基于 WebView2，降级方案已规划)

## 数据库层（补充）
- [x] **书源 URL 迁移** FK 处理方案已分析 (7 步原子事务: PRAGMA defer_foreign_keys + insertOrAbort + 前缀替换)
- [x] **缓存目录迁移**方案已分析 (book_cache/书名前9字符+MD5(bookUrl) 重命名)

## 网络层
- [x] OkHttp 配置已分析 (超时/SSL/UA/Cookie/Cronet)
- [x] dio 替代方案已确定
- [x] Cookie 管理方案已规划

## 阅读器
- [x] 阅读器架构已分析 (ReadView→PageView→ContentTextView)
- [x] 翻页动画已分析 (6 种: 仿真/覆盖/滑动/滚动/水平/无动画)
- [x] 分页算法已理解 (ChapterProvider → TextPage/TextLine)
- [x] Flutter 实现方案已确定 (CustomPainter + PageView)
- [x] 夜间模式、字体、行距配置已规划
- [x] 仿真翻页复杂度已评估 (贝塞尔曲线 + 矩阵变换 + 阴影，**难度高**)

## 依赖选择
- [x] 所有关键依赖已列出并标注版本
- [x] Kotlin → Dart 技术映射已完整对应
- [x] 已确认 Flutter Windows 平台兼容性
- [x] **webview_windows** 已添加为依赖

## 工作量评估（修正版）
- [x] 7 个阶段已规划，每阶段有明确交付物
- [x] 总工时评估 **18-25 周**（原估 13-19 周，上调约 30%）
- [x] 关键风险已识别并分级 (**CSS 选择器高风险、JS 引擎高风险、仿真翻页中风险、WebView 中风险**)
- [x] 开发顺序建议已给出 (先简后繁策略)

## 书源兼容性
- [x] JSON 格式导入导出方案已确认
- [x] 规则字段 JSON 序列化/反序列化方案已规划
- [x] 书源 URL 迁移 FK 处理方案已确认

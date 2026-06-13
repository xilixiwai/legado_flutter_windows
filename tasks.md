# Legado-Windows 开发任务清单

## P0 - 项目初始化 + 数据库 (2-3 周)

### T1: Flutter 项目创建与目录搭建
- [x] `flutter create --platforms=windows legado_windows`
- [x] 配置 pubspec.yaml (所有依赖，含 webview_windows)
- [x] 创建完整目录结构 (core/data/network/analyzer/model/providers/ui/help)
- [x] 配置 analysis_options.yaml (使用 flutter_lints)

### T2: drift 数据库定义
- [x] 创建 20 个 Table 定义文件
- [x] 创建 1 个 View 定义文件 (BookSourcePartView)
- [x] 创建 AppDatabase 主类
- [x] 运行 `dart run build_runner build` 生成代码
- [x] 实现数据库初始化 (默认分组、数据修复)

### T3: DAO 接口实现
- [x] BookDao (CRUD、按分组查询、排序、更新检查)
- [x] BookSourceDao (CRUD、启用/禁用、批量操作、搜索)
- [x] BookChapterDao (CRUD、按书籍查询、replaceChapterUrls 前缀替换)
- [x] SearchBookDao (CRUD、按书源查询)
- [x] 其余 17 个 DAO

### T3.5: 书源 URL 迁移逻辑
- [x] PRAGMA defer_foreign_keys + insertOrAbort 事务
- [x] chapters.bookUrl 前缀替换 SQL
- [x] books.bookUrl/tocUrl 前缀替换 SQL
- [x] searchBooks.origin 更新
- [x] 缓存目录迁移 (book_cache/ 重命名)
- [x] SourceConfig 清理
- [x] 单元测试 (验证 FK 不报 787 错误)

### T4: 数据实体类
- [x] 21 个 Entity data class (含 copyWith)
- [x] 7 个 Rule 子类 (SearchRule, TocRule 等)
- [x] JSON 序列化/反序列化 (fromJson/toJson)
- [x] BaseBook、BaseSource 接口抽象

### T5: 单元测试 - 数据库层
- [x] 每个 DAO 至少 3 个测试用例 (共 210 个测试，覆盖 17 个 DAO)
- [x] 外键级联删除测试
- [x] 唯一约束测试

## P1 - 规则解析引擎 (5-6 周) -- 修正：原估 3-4 周

### T6: RuleAnalyzer 规则切分器
- [x] Dart 重写平衡组切分算法
- [x] `splitRule("&&", "||", "%%")` 实现
- [x] `chompBalanced` / `chompCodeBalanced` 实现
- [x] `innerRule` 内嵌规则替换
- [x] 单元测试覆盖 (36个测试)

### T7: AnalyzeByJSonPath
- [x] 集成 json_path 包
- [x] 实现 `getString` / `getStringList` / `getObject`
- [x] 支持 `&&` / `||` / `%%` 组合逻辑
- [x] 支持内嵌规则 `{$.path}` 语法
- [x] 单元测试 (28个测试)

### T8: AnalyzeByRegex
- [x] Dart RegExp 实现链式正则
- [x] `getElement` / `getElements` 实现
- [x] 分组提取 ($0-$9)
- [x] 单元测试 (21个测试)

### T9: AnalyzeByJSoup (CSS 选择器) -- **难度高，约 800-1000 行自定义代码**
- [x] 集成 package:html
- [x] 实现基础 CSS 选择器 (利用 querySelector)
- [x] 实现 `:has(selector)` 伪类 (先查子树再回溯父节点)
- [x] 实现 `:contains(text)` / `:containsOwn(text)` 伪类
- [x] 实现 `:matches(regex)` / `:matchesOwn(regex)` 伪类
- [x] 属性提取 (@text, @ownText, @html, @all, @textNodes)
- [x] 元素选择 (@tag.xxx, @class.xxx, @id.xxx, @text.xxx)
- [x] 索引筛选 ([-1], [0:3], [0:10:2], [!...]) + .xxx/!xxx 语法
- [x] 链式规则 (@ 分隔，平衡组检测)
- [x] 组合规则 (&&/||/%%)
- [x] XML 解析模式 (package:xml)
- [x] 单元测试 (16个测试)

### T10: AnalyzeByXPath
- [x] 集成 xpath_selector 包
- [x] Jsoup Element 到 XPath 节点的转换
- [x] 组合规则支持
- [x] 单元测试 (20个测试)

### T11: JS 引擎集成 + 99 个 JsExtensions 方法
- [x] 集成 flutter_js 或 QuickJS
- [x] 实现 HTTP/网络方法 (13个): ajax, ajaxAll, connect, get, head, post, webView, webViewGetSource, webViewGetOverrideUrl, startBrowser, startBrowserAwait
- [x] 实现 Cookie/缓存方法 (4个): getCookie, cacheFile
- [x] 实现编解码方法 (16个): base64Decode/Encode (多重载), hexDecode/Encode, encodeURI, strToBytes, bytesToStr
- [x] 实现加解密方法 (12个): md5Encode, createSymmetricCrypto (4重载), createAsymmetricCrypto, createSign, digestHex, digestBase64Str, HMacHex, HMacBase64
- [x] 实现字符串方法 (7个): htmlFormat, t2s, s2t, toNumChapter, toURL, getWebViewUA
- [x] 实现文件 I/O 方法 (8个): getFile, readFile, readTxtFile, deleteFile, downloadFile, importScript, getTxtInFolder
- [x] 实现压缩/解压方法 (14个): unzipFile, un7zFile, unrarFile, getZip/Rar/7z StringContent/ByteArrayContent
- [x] 实现 QueryTTF 字体反爬虫解析器 (~700行): 7个TTF表解析(cmap/loca/maxp/glyf/head/name) + replaceFont
- [x] 实现时间/调试/工具方法 (11个): timeFormatUTC, log, toast, randomUUID, androidId, openUrl 等
- [x] 实现 WebView 集成 (webview_windows 封装为 webView/webViewGetSource)
- [x] 实现 jsLib 共享作用域
- [x] 实现 script 编译缓存 (LRU)
- [x] 集成测试 (使用真实书源的 JS 代码)

### T12: AnalyzeRule + AnalyzeUrl
- [x] AnalyzeRule 规则调度中心
    - 模式自动识别 (@CSS/@XPath/@Json/自动检测)
    - SourceRule 解析与变量替换
    - getString / getStringList / getElements 入口
    - evalJS 方法
    - @put/@get 变量操作
    - {{js}} 内嵌表达式
    - ## 正则替换
- [x] AnalyzeUrl URL 解析器
    - 搜索/发现 URL 模板展开
    - <page> 页码替换
    - 请求参数解析 (method/headers/body)
    - HTTP 请求发送
- [x] 单元测试 + 集成测试 (30个测试)

## P2 - 书源管理 + 搜索 (2-3 周) -- 修正：原估 1-2 周

### T13: 书源管理界面
- [x] 书源列表页面 (搜索、筛选、排序)
- [x] 书源编辑页面 (全部字段可编辑)
- [x] 书源启用/禁用/删除
- [x] 书源导入 (JSON 文件/URL/剪贴板)
- [x] 书源导出 (JSON 格式，与原版兼容)
- [x] 书源分组管理
- [x] **书源 URL 迁移 UI** (调用 T3.5 的迁移逻辑)

### T14: WebBook 搜索实现
- [x] WebBook.searchBookAwait 完整流程
- [x] BookList.analyzeBookList 列表解析
- [x] 搜索页面 UI
- [x] 搜索结果列表 UI (卡片式/列表式)
- [x] 搜索关键词历史记录

## P3 - 书籍详情 + 目录 (1-2 周)

### T15: 书籍详情页
- [x] BookInfo 解析实现
- [x] 详情页 UI (封面、书名、作者、简介)
- [x] 加入书架功能
- [x] 换源功能
- [x] 日志系统创建 (logger.dart，5个模块级别的LogHelper)
- [x] 在book_info.dart、web_book.dart、analyze_rule.dart植入日志调用

### T16: 章节目录 (T10过后开始)
- [x] 编码时同步植入日志调用
- [x] BookChapterList 解析实现 (含多页目录)
- [x] 目录列表 UI (正序/倒序)
- [x] 章节缓存标记
- [x] 更新检查

## P4 - 阅读器 (4-6 周) -- 修正：原估 3-4 周

### T17: 分页排版引擎
- [x] ChapterProvider 分页算法
- [x] TextPainter 文字测量
- [x] TextPage / TextLine / TextColumn 数据模型
- [x] 中文断行处理
- [x] 图片尺寸测量
- [x] 分页结果缓存

### T18: 文字渲染
- [x] CustomPaint 绘制 TextPage
- [x] 字体、行距、颜色、背景渲染
- [x] 图片渲染
- [x] 标题渲染

### T19: 翻页组件
- [x] PageView 基础翻页 (无动画)
- [x] 平移翻页 (SlideDelegate)
- [x] 滚动翻页 (ScrollDelegate)
- [x] 覆盖翻页 (CoverDelegate)
- [x] 仿真翻页 (SimulationDelegate)
- [ ] **补充：键盘翻页（←→、PageUp/Down、空格）** 🔄
- [ ] **补充：鼠标滚轮翻页**
- [ ] **补充：点击页面左右区域翻页**
- [ ] **补充：翻页快捷键自定义**

> ⚠️ **仿真翻页**：已实现，但 Windows 桌面端触摸屏用户极少，后续维护优先级可降至 P6。
> ⚠️ **上述补充项**：T19 开发时未考虑桌面端操作习惯（方向键、滚轮等），需在 T20 完成后回头补上。

### T20: 阅读器功能
- [x] BookContent 正文获取 (含多页正文拼接)
- [x] ContentProcessor 内容处理 (替换规则)
- [x] 阅读进度记录与恢复
- [x] 阅读菜单 (进度条、目录、设置)
- [x] 夜间模式
- [x] 自定义字体/行距/背景
- [x] 章节间预加载

## P5 - 书架管理 (1 周)

### T21: 书架界面
- [x] 网格布局
- [x] 列表布局
- [x] 分组筛选
- [x] 书籍排序 (手动/最近阅读/最近添加)
- [x] 书籍删除/编辑
- [x] 本地书籍导入 (TXT)

## P6 - 精细打磨 (2-3 周)

### T22: 替换规则
- [x] 替换规则 CRUD
- [x] 替换规则应用到正文
- [x] 替换规则导入/导出

### T23: 其他功能
- [x] 书签管理
- [x] 阅读记录统计
- [x] 键盘快捷键 (翻页、菜单)
- [x] 窗口大小适配 (最小尺寸、响应式布局)

### T24: TTS 听书功能（阅读器稳定后添加）
- [x] 本地 TTS 引擎集成（flutter_tts / SAPI）
- [x] 在线 TTS 书源播放引擎
- [x] 悬浮播放控制条 UI
- [x] 语速/音调调节
- [x] TTS 书源管理界面

### T25: 质量保证
- [x] 解析引擎完整单元测试 (165个测试全部通过)
- [x] 真实书源端到端测试 (至少 5 个不同类型的书源)
- [x] 性能测试 (大章节分页、长列表滚动)
- [x] 错误处理与用户提示

# Legado Windows

Legado 阅读 Windows 桌面版 — 基于 Flutter 开发的多源网络小说阅读器，面向 Windows 桌面环境独立开发和维护。

> 本项目历史上参考了 [legado](https://github.com/gedoor/legado)（Legado 阅读 3.0，Android）的部分功能、设计与实现思路，在保留其书源规则格式兼容能力的基础上，针对 Windows 桌面端独立实现。
>
> **独立项目定位**：官方上游仓库已于 2026-05-27 清空并停止更新（[公告](https://github.com/gedoor/legado)）。本项目不再跟踪原项目更新，也不以原项目的维护状态作为开发前提；Legado 社区延续仓库与复刻项目仍保持活跃，仅在遇到具体功能需求或技术问题时作为候选参考之一。背景与参考规则见 [docs/adr/ADR-0002-independent-upstream-policy.md](docs/adr/ADR-0002-independent-upstream-policy.md)。

## 功能特性

### 书源引擎
- 完整的 Legado 书源规则解析（CSS / XPath / JSONPath / Regex / JS）
- `webView` 参数支持（通过无头 WebView 加载 JS 渲染页面）
- `book` / `chapter` 对象注入 JS 运行时
- `nextContentUrl` 多页正文拼接
- `chapterList` 反序支持（`-` 前缀）
- 正文替换规则（逐行过滤，兼容 Legado 格式）
- `sourceRegex` / `webJs` 字段支持

### 阅读器
- 自定义排版引擎（分页、字体、行距、边距可调）
- 翻页模式：覆盖、滑动、仿真、滚动
- 章节目录侧边栏（搜索、书签）
- 章节预加载（内存 + 持久化双层缓存）
- 章节内容持久化缓存（已读章节永久保存，无需重新加载）
- 全文搜索（正文内搜索关键词，高亮跳转）
- 阅读进度记录与书签
- TTS 朗读（系统 TTS / HTTP TTS）

### 书架与书源
- 书架管理（分组、排序、批量换源）
- 书源导入（本地 JSON / 在线订阅）
- 书源编辑器（可视化规则编辑 + 测试）
- 书源登录（WebView 登录页）
- 发现页（书源探索）

### 其他
- RSS 订阅阅读
- 替换规则管理
- 本地 TXT / EPUB 导入
- 窗口管理（最小尺寸、标题栏自定义）
- 日志查看器

## 技术栈

| 模块 | 技术 |
|------|------|
| 框架 | Flutter 3.x + Dart 3.x |
| 数据库 | Drift (SQLite) |
| 网络 | Dio + SourceCookieStore（Cookie 管理） |
| HTML 解析 | html + xpath_selector + xpath_selector_html_parser |
| JSON 解析 | json_path |
| JS 引擎 | flutter_js |
| 状态管理 | Provider + ChangeNotifier |
| TTS | flutter_tts / audioplayers |
| WebView | webview_windows |

## 项目结构

```
lib/
├── analyzer/          # 规则解析引擎（CSS/XPath/JSON/Regex/JS）
├── data/              # 数据层
│   ├── dao/           # 数据访问对象
│   ├── database/      # Drift 数据库定义
│   └── entities/      # 实体模型
├── loader/            # 无头 WebView 加载器（用于 JS 动态页面）
├── model/             # 业务逻辑
│   ├── local_book/    # 本地书籍解析（TXT/EPUB）
│   └── ...            # 在线书源、目录、正文、预加载等
├── providers/         # 状态管理
├── ui/                # 界面
│   ├── book_info/     # 书籍详情
│   ├── bookshelf/     # 书架
│   ├── reader/        # 阅读器
│   ├── rss/           # RSS
│   ├── search/        # 搜索与发现
│   ├── settings/      # 设置
│   └── source/        # 书源管理
├── utils/             # 工具类
└── main.dart          # 入口
```

## 快速开始

### 环境要求

- Flutter 3.x / Dart 3.x
- Windows 10 或更高版本

### 安装依赖

```bash
flutter pub get
```

### 生成数据库代码

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 运行

```bash
flutter run -d windows
```

### 构建发布版

```bash
flutter build windows --release
```

产物位置：`build/windows/x64/runner/Release/`

## 书源兼容性

本项目兼容 Legado 3.0 书源格式，支持以下规则类型：

| 规则类型 | 语法示例 |
|---------|---------|
| CSS 选择器 | `tag.a@href`, `div.content@text` |
| XPath | `//div[@class="list"]/a` |
| JSONPath | `$.data.books[*]` |
| 正则 | `##regex##replacement` |
| JS | `<js>result.replace(...)</js>` |
| 模板 | `{{rule1}}-{{rule2}}` |
| 备用规则 | `rule1\|\|rule2` |

## 日志

- 普通模式：仅显示缓存命中、章节加载等关键信息
- 调试模式：额外显示规则解析、HTML 清理等详细日志

## 已知限制

- `webJs` 字段支持有限（Windows 平台 WebView 环境限制）
- 正文图片 headers 自定义暂未实现

## 致谢

- [legado](https://github.com/gedoor/legado) — 原始 Android 项目
- [Flutter](https://flutter.dev) — 跨平台 UI 框架

## 许可证

本项目采用 **GNU General Public License v3.0 or later（GPL-3.0-or-later）** 开源。

- 完整许可证文本见 [LICENSE](LICENSE)。
- 项目版权与上游致谢见 [NOTICE](NOTICE)。
- 内嵌第三方组件的许可证见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

本项目是基于 Flutter 的 Legado Windows 适配实现；Legado 原始 Android 项目由 gedoor 维护，并采用 GPLv3。分发本项目的修改版或二进制版本时，应同时提供对应源代码、保留版权及许可证声明，并遵守 GPLv3 的完整条款。

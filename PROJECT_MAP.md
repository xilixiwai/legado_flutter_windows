# Legado Windows 项目地图

本文件是按需使用的模块导航索引，不是规范或项目状态的权威来源。项目规则见 `AGENTS.md`，开发流程见 `docs/DEVELOPMENT_LOOP.md`，当前基线与交接状态见 `docs/WORK_LOG.md`；具体行为以当前源码和测试为准。任务涉及跨模块定位或结构变化时再查阅本地图。

## 目录职责

```text
lib/
├── main.dart                 # 应用启动、Provider 装配与主界面
├── analyzer/                 # 书源规则表达式与 JavaScript 解析
├── config/                   # 应用版本与通用常量
├── data/
│   ├── database/             # Drift 表、迁移与数据库初始化
│   ├── dao/                  # 数据访问
│   └── entities/             # 业务与数据库实体
├── loader/                   # 无头 WebView 加载
├── model/                    # 网络、内容、备份、TTS 等业务服务
│   └── local_book/           # TXT / EPUB 导入与解析
├── providers/                # ChangeNotifier 状态管理
├── ui/                       # 页面与交互
│   ├── bookshelf/            # 书架
│   ├── reader/               # 阅读器、分页显示与朗读控件
│   ├── search/               # 搜索与发现
│   ├── source/               # 书源管理
│   ├── settings/             # 设置与 TTS 引擎配置
│   ├── book_info/            # 书籍详情
│   ├── rss/                  # RSS
│   └── theme/                # 应用主题、背景与公共视觉组件
└── utils/                    # 日志、路径、窗口、Cookie 等通用工具

test/                         # 按模块组织的单元与 Widget 测试
docs/                         # 开发流程、决策、审计与阶段性资料
```

## 常用定位

| 任务 | 入口 |
|---|---|
| 应用启动与依赖装配 | `lib/main.dart` |
| 应用版本与通用常量 | `lib/config/app_version.dart`、`lib/config/app_constants.dart` |
| 书源规则与脚本 | `lib/analyzer/`、`lib/model/analyze_url.dart`、`lib/model/web_book.dart` |
| 网络与 Cookie | `lib/model/dio_helper.dart`、`lib/utils/source_cookie_store.dart` |
| WebView 动态页面 | `lib/loader/web_view_loader.dart` |
| 数据结构、迁移与查询 | `lib/data/database/`、`lib/data/dao/` |
| 主题与应用背景 | `lib/ui/theme/app_theme.dart`、`lib/ui/theme/app_background.dart`、`lib/providers/read_config_provider.dart` |
| 书架与全局导航 | `lib/ui/bookshelf/`、`lib/main.dart` |
| 阅读器行为 | `lib/ui/reader/read_page.dart`、`lib/ui/reader/read_view.dart` |
| 本地 TXT / EPUB | `lib/model/local_book/`、`lib/ui/reader/` |
| 书源管理与搜索 | `lib/ui/source/`、`lib/ui/search/`、`lib/providers/` |
| TTS 配置与播放 | `lib/ui/settings/tts_engine_page.dart`、`lib/providers/tts_provider.dart`、`lib/model/online_tts_service.dart`、`lib/ui/reader/tts_control_bar.dart` |
| 备份与恢复 | `lib/model/backup_service.dart`、`lib/ui/settings/` |
| 对应测试 | `test/` 中与模块同名或同目录的测试 |

阅读器分页与绘制的项目约束见 `AGENTS.md`；不要从旧目录树推断已删除的实现仍然存在。动态配置和实现细节以源码为准，不在本地图中重复维护。

## 项目资料

- `docs/DEVELOPMENT_LOOP.md`：验证、版本和交付流程。
- `docs/VERSIONING.md`：产品版本与发布规则。
- `docs/adr/`：已确认的架构与项目治理决策。
- `docs/WORK_LOG.md`：当前状态、必要决策和交接记录；按任务相关性查阅历史。

模块入口或职责变化时同步更新相关行；本地图不依赖特定 Agent 或生成器。

# 月隐山海设计参考

本目录保存仅供开发对照的设计参考图，不得加入 Flutter 运行时资源清单。现行主题结构和视觉规则见[月隐山海主题规范](../../../docs/themes/MOON_HIDDEN_SEA.md)；全应用真实页面与功能入口见[页面功能地图](../../../docs/themes/PAGE_FEATURE_MAP.md)；新增主题的底图和 Token 扩展约束见[主题系统指南](../../../docs/themes/THEME_SYSTEM_GUIDE.md)。

## 素材映射

| 用途 | 仓库内文件 | 原始文件名 | 尺寸／比例 | 字节数 | SHA-256 | 进入运行时 |
| --- | --- | --- | ---: | ---: | --- | --- |
| 唯一共享场景背景：湖面、右上月亮与楼阁、山峦、樱花及左下羽翼；无 UI | [`assets/themes/moon_hidden_sea/backgrounds/moon_lake.png`](../../themes/moon_hidden_sea/backgrounds/moon_lake.png) | `月隐山海背景图.png` | 2048×1152／16:9 | 7,081,364 | `2a8308823704a2b6f14b8f9342eec04d566181b8ea0fce2865292d56413f1d61` | 是，由 `AppBackgroundCatalog` 注册 |
| 书架完整界面与全局外壳参考；含顶部搜索、继续阅读、书籍及统计卡 | `bookshelf_reference.png` | `月隐山海设计图.png` | 1254×1254／1:1 | 1,968,557 | `1e4fe537b9d949fdc5d273ae55bf1cab55fd8f1c48cf3f74f7c15bb670df7c18` | 否 |
| 阅读设置参考；含正文主题、字体、字号、行距和显示选项 | `reading_settings_reference.png` | `月隐山海功能图.png` | 1254×1254／1:1 | 1,751,010 | `2aea4a27f432bcfb81b63f2595780a00c538379a4b3dc39949ff1bc50863bd01` | 否 |

SHA-256 和尺寸按仓库内文件实查；原设计素材曾以同卷 NTFS 硬链接整理，本地外层根目录原图不作为运行时或跨机器路径依赖。运行时清单由 `assets/themes/moon_hidden_sea/theme_config.json` 管理，本目录仅供人工按需查看。

原始设计资料没有提供独立的发现／书源探索、书城、笔记、统计、详情、书源管理或订阅页设计图。后续页面以真实功能入口和[页面功能地图](../../../docs/themes/PAGE_FEATURE_MAP.md)为准，不从命名或设计稿中的示例账号、书籍及数字推导出不存在的产品功能。

---
name: "project-mapper"
description: "Generates a structured project map (PROJECT_MAP.md) for the current Flutter project. Invoke when user says '生成项目地图', '分析项目结构', 'project map', or when starting a complex task that requires understanding the full codebase."
---

# Project Mapper (项目地图生成器)

你是一个 Flutter 项目架构师。你的任务是对当前项目进行全面扫描，生成一份结构化的 `PROJECT_MAP.md` 文档。这份文档将成为未来协作的"项目手册"，帮助快速定位文件、理解逻辑，减少重复搜索。

## 触发条件

- 用户说"生成项目地图"、"分析项目结构"、"project map"
- 开始一个复杂任务前需要理解整个代码库
- 用户问"这个项目是做什么的"

## 执行步骤

### 第一步：扫描目录结构

使用 `LS` 和 `Glob` 工具扫描 `lib/` 目录：

```
LS path: lib/
Glob pattern: lib/**/*.dart
```

记录所有子目录和文件，生成目录树。

### 第二步：分析目录职责

分析 `lib/` 下每个子文件夹的核心职责：

| 目录 | 职责 |
|------|------|
| `ui/` | 页面组件（按功能模块分组） |
| `model/` | 业务逻辑和数据服务 |
| `providers/` | 状态管理（Provider/ChangeNotifier） |
| `data/` | 数据层（DAO、数据库、实体） |
| `analyzer/` | 规则解析引擎 |
| `utils/` | 工具类 |

### 第三步：识别核心文件

并行搜索以下内容：

1. **路由配置**: 搜索 `MaterialApp` 或 `Navigator.push`，找到路由定义
2. **状态管理**: 搜索 `extends ChangeNotifier` 或 `Provider`，找出所有 Provider
3. **网络层**: 搜索 `Dio` 或 `_dio`，找到网络请求入口
4. **数据库**: 搜索 `extends Table`，找出所有数据库表
5. **核心服务**: 读取 `lib/model/` 下关键文件的类定义和方法签名

### 第四步：生成 PROJECT_MAP.md

在项目根目录创建 `PROJECT_MAP.md`，必须包含以下章节：

#### 4.1 项目概览

```markdown
## 项目概览

- **项目名称**: xxx
- **技术栈**: Flutter + Provider + Drift + Dio
- **平台**: Windows Desktop
- **功能**: xxx
```

#### 4.2 目录结构

```markdown
## 目录结构

lib/
├── main.dart              # 应用入口
├── ui/                    # 页面组件
│   ├── reader/            # 阅读器
│   ├── search/            # 搜索
│   ├── bookshelf/         # 书架
│   ├── book_info/         # 书籍详情
│   ├── source/            # 书源管理
│   └── settings/          # 设置
├── model/                 # 业务服务
├── providers/             # 状态管理
├── data/                  # 数据层
│   ├── database/          # Drift 数据库
│   ├── entities/          # 数据实体
│   └── dao/               # 数据访问对象
├── analyzer/              # 规则解析引擎
└── utils/                 # 工具类
```

#### 4.3 核心文件表

```markdown
## 核心文件表

| 文件路径 | 主要职责 | 关键类/方法 |
|---------|---------|------------|
| lib/ui/reader/read_page.dart | 阅读器主页面 | ReadPage, _loadChapterContent |
| lib/model/book_chapter_list.dart | 章节列表获取 | BookChapterListService.getChapterList |
| lib/model/book_content.dart | 正文内容获取 | BookContentService.getContent |
| ... | ... | ... |
```

#### 4.4 状态管理

```markdown
## 状态管理 (Providers)

| Provider | 文件路径 | 职责 |
|----------|---------|------|
| BookSourceProvider | lib/providers/book_source_provider.dart | 书源状态管理 |
| SearchProvider | lib/providers/search_provider.dart | 搜索状态管理 |
| ... | ... | ... |
```

#### 4.5 数据库表

```markdown
## 数据库表

| 表名 | 实体类 | 文件路径 |
|------|--------|---------|
| book_sources | BookSource | lib/data/entities/book_source.dart |
| books | Book | lib/data/entities/book.dart |
| ... | ... | ... |
```

#### 4.6 关键配置

```markdown
## 关键配置

| 配置项 | 位置 | 默认值 |
|--------|------|--------|
| 日志级别 | lib/utils/logger.dart | info |
| 请求超时 | lib/model/book_chapter_list.dart | 30s |
| ... | ... | ... |
```

### 第五步：添加使用规则

在文档末尾添加：

```markdown
## 使用规则

在未来的开发任务中，应优先查阅此地图来定位文件和理解结构，而不是盲目搜索。
当项目结构发生重大变化时，应更新此文档。
```

## 输出要求

1. 生成的 `PROJECT_MAP.md` 文件路径
2. 简要总结项目的架构特点
3. 列出项目的主要功能模块

## 注意事项

- 只分析 `lib/` 目录，忽略 `build/`、`.dart_tool/` 等生成目录
- 优先关注修改频繁的核心文件
- 表格中的文件路径使用相对路径（相对于项目根目录）
- 不要包含第三方库的内部实现细节

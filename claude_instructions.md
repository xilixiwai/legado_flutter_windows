# Legado Windows 开发指令

> 工作流程：Claude 出架构分析 → Skill 文档 → mimo 按说明修改 → 编译测试 → 反馈

---

## 模式 1：Loop until done（修复循环）

每次修复遵循以下循环，直到停止条件全部满足才结束。

### 当前停止条件

所有 GB18030 测试书（极品家丁等）满足：
- [ ] 打开不崩溃
- [ ] 所有章节正文无 PUA 乱码（U+E000-F8FF）
- [ ] 所有章节无 U+FFFD 替换字符
- [ ] 窗口缩放到 800×600 时正文完整显示、自动重排
- [ ] 窗口最大化时正文填满、不空白

### 循环流程

```
Claude 出 diff → mimo 应用 → 编译运行 → 反馈结果
     ↑                                    │
     └────────── 仍有问题 ────────────────┘
                      │
                      ↓ 无问题 → ✅ 完成
```

每次反馈时请说明：**通过了哪些条件、卡在哪个条件上、具体现象**。Claude 根据反馈决定下一步。

---

## 模式 2：Classify-and-act（问题分类）

遇到 bug 时先分类，再按对应流程处理：

| 类型 | 判断依据 | 处理流程 |
|------|---------|---------|
| 🔤 编码问题 | 乱码、解码崩溃、字符显示异常 | 查编码库参数 → 查 sanitize 逻辑 → 查章节边界 |
| 🎨 UI/渲染问题 | 文字重叠、控件错位、缩放不跟随 | 查 widget layout → 查 MediaQuery → 查 CustomPaint |
| ⚡ 性能问题 | 翻页卡顿、加载慢、内存占用高 | 查 Isolate 使用 → 查分页算法 → 查缓存策略 |
| 🔊 TTS 问题 | 语音不切换、双音并发、崩溃 | 查引擎模式守卫 → 查共享状态竞态 → 查 Completer 生命周期 |

Claude 会在 diff 开头标注 `[类型]` 方便定位。

---

## 模式 3：Fan-out-and-synthesize（多文件修改）

涉及 2 个以上文件的修改，Claude 会：

1. **并行分析**：每个文件独立分析改动点
2. **合成 diff**：合并成一份完整的 claude_instructions.md
3. **标注文件依赖**：如果有顺序依赖（如 pubspec.yaml 必须先改），会标注

---

## 模式 4：代码审查清单（每次修改后逐项检查）

每次写 diff 前，Claude 会逐项检查新增/修改的代码：

### 🔌 资源生命周期
- [ ] **Stream.listen** → 返回值 `StreamSubscription` 是否被存储？cancel 路径在哪？是否每次 `listen` 前先取消旧订阅？
- [ ] **Completer** → 所有代码路径（正常完成、异常、取消）是否都 complete 了？有没有可能悬空？
- [ ] **Isolate.spawn/run** → kill 路径在哪？（stop、dispose、异常）是否确保一定会被执行？
- [ ] **AudioPlayer** → dispose 路径在哪？stop 后是否 dispose？
- [ ] **永久回调** → `setCompletionHandler`、`.listen()`、`onXxx` 等全局注册的回调，在模式/引擎/页面切换后是否仍可能触发？所有活跃状态下是否都做了守卫？

### 🛡️ 异常安全
- [ ] **try-finally** → 涉及 Completer/StreamSubscription/资源分配的方法，是否有 try-finally 确保释放？
- [ ] **异步链** → 异步方法中抛出异常，是否会被静默吞掉（空 catch）？调用方能否感知？

### 🧹 状态一致性
- [ ] **dispose() 同步更新** → 本次新增了字段/资源 → dispose() 是否也同步增加了清理代码？
- [ ] **notifyListeners 防重入** → 回调中调用 notifyListeners 是否会导致无限循环？是否有 `_state` 守卫？
- [ ] **并行数组一致性** → 两个 `List` 存在下标映射关系时（如 `validIndices[idx]` → `_sentences`），列出所有读路径和写路径，逐条验证索引含义一致
- [ ] **变量提级审计** → 局部变量改为实例字段后，grep 类中所有写入该字段的地方（包括回调、handler、异步块），确保新写入者不污染旧逻辑

### 🧪 并行安全
- [ ] **竞态防护** → 异步操作之间是否有 `_speakGeneration` 或类似代际检查，防止旧执行流覆盖新状态？
- [ ] **全局可变状态** → 异步方法中跨 await 访问/修改 `_state`、`_sentences` 等字段，是否安全？

---

## N53：正文设置增加字体样式开关

**原因**：N52 的加粗/斜体渲染已实现，但没有 UI 开关控制是否启用，用户无法感知或配置。

**类型**：🎨 UI/渲染问题

**涉及文件**：
- `lib/ui/reader/page_entities/read_config.dart`
- `lib/providers/read_config_provider.dart`
- `lib/providers/read_config_provider.dart`
- `lib/ui/reader/provider/chapter_provider.dart`
- `lib/ui/settings/settings_page.dart`

---

### 改动 1：ReadConfig 增加 enableTextStyles 字段（read_config.dart）

**a) 添加字段**——在 `progressDisplay` 之后、`const ReadConfig({` 的构造函数参数中，在 `this.progressDisplay` 之后添加：

```dart
    this.enableTextStyles = true,
```

**b) 添加声明**——在 `final ProgressDisplay progressDisplay;` 之后添加：

```dart
  final bool enableTextStyles;
```

**c) 更新 `copyWith`**——在参数列表和返回值中增加 `enableTextStyles`：

```dart
    bool? enableTextStyles,
    ...
    return ReadConfig(
      ...
      progressDisplay: progressDisplay ?? this.progressDisplay,
      enableTextStyles: enableTextStyles ?? this.enableTextStyles,
    );
```

---

### 改动 2：ReadConfigProvider 持久化开关（read_config_provider.dart）

**a) 添加 key 常量**——在 `_keyProgressDisplay` 之后添加：

```dart
  static const _keyEnableTextStyles = 'config_enable_text_styles';
```

**b) `load()` 中读取**——在 `progressDisplay` 读取之后添加：

```dart
        enableTextStyles: prefs.getBool(_keyEnableTextStyles) ?? true,
```

**c) `_save()` 中保存**——在 `progressDisplay` 保存之后添加：

```dart
      await prefs.setBool(_keyEnableTextStyles, _globalConfig.enableTextStyles);
```

---

### 改动 3：PageProvider 按开关决定是否解析样式（chapter_provider.dart）

在 `paginate` 方法中，将样式解析改为条件执行。找到：

```dart
    // 解析样式标记并保存每个字符的样式信息
    final styledSegments = parseStyledContent(content);
    _currentStyledSegments = styledSegments;
    // 重建纯文本用于分段（去掉标记）
    final plainContent = styledSegments.map((s) => s.text).join();
```

改为：

```dart
    // 根据配置决定是否解析样式标记
    final bool enableStyles = _enableTextStyles;
    final List<StyledSegment> styledSegments;
    final String plainContent;
    if (enableStyles) {
      styledSegments = parseStyledContent(content);
      _currentStyledSegments = styledSegments;
      plainContent = styledSegments.map((s) => s.text).join();
    } else {
      styledSegments = [StyledSegment(text: content)];
      _currentStyledSegments = styledSegments;
      plainContent = content;
    }
```

**同时**：在 `PageProvider` 类中添加 `_enableTextStyles` 字段和构造函数参数：

```dart
class PageProvider {
  final ReadConfig config;
  final double pageWidth;
  final double pageHeight;
  final bool _enableTextStyles;
  final Map<String, List<TextPage>> _cache = {};
  List<StyledSegment>? _currentStyledSegments;

  PageProvider({
    required this.config,
    required this.pageWidth,
    required this.pageHeight,
  }) : _enableTextStyles = config.enableTextStyles;
```

---

### 改动 4：ReadPage 创建 PageProvider 时自动传入（read_page.dart）

PageProvider 从 `ReadConfig` 读取 `enableTextStyles`，无需额外修改。`read_page.dart` 中所有创建 `PageProvider` 的地方（`_initReader`、`_loadChapterContent`、`_reflowPages`）都传入 `config`，开关会自动生效。

---

### 改动 5：设置页增加开关（settings_page.dart）

在正文设置区域找到字体相关设置，在其中添加一个「启用字体样式」开关。

找到设置页中字体设置的部分（通常在字体大小、行距等附近），添加：

```dart
            SwitchListTile(
              title: const Text('启用字体样式'),
              subtitle: const Text('支持 **粗体** *斜体* <b> <i> 等标记'),
              value: context.watch<ReadConfigProvider>().globalConfig.enableTextStyles,
              onChanged: (value) async {
                final config = context.read<ReadConfigProvider>();
                await config.updateGlobalConfig(
                  config.globalConfig.copyWith(enableTextStyles: value),
                );
              },
            ),
```

*实际插入位置请参考 settings_page.dart 中字体相关设置的布局，选择合适的 SwitchListTile 位置。*

---

## 修改记录

> N15-N53 已全部完成并编译通过，详见 git 历史。

### 补充修复

1. **设置面板实时预览优化** — `onConfigPreview` 只更新配置不触发重新分页，关闭面板时才执行重操作
2. **正文设置面板添加「启用字体样式」开关** — 在首行缩进开关下方添加，控制是否解析 `**粗体**` `*斜体*` 标记

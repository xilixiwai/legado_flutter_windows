# 规则引擎完善清单

## 背景

当前 Windows 项目的规则引擎只实现了部分功能，导致遇到复杂书源规则时反复出现问题。
需要系统性地补全所有缺失的规则能力。

## 已实现的功能

- ✅ JSONPath 解析（`$.rows[*]`）
- ✅ CSS 选择器解析（`div.class`）
- ✅ 正则表达式解析（`/regex/`）
- ✅ 基础 JSON 解析（支持 JS 对象字面量）
- ✅ 嵌套路径自动检测（`$.resourceName` → `$.data.bookInfo.resourceName`）
- ✅ 字段名自动检测（data/rows/list/items/result/content/records）
- ✅ 链式规则（`$.serialID\n@js:...`）
- ✅ @js: 动态执行
- ✅ <js></js> 标签支持
- ✅ || 备选规则（部分实现）

## 待实现功能

### P1 - 核心功能（必须完成）

#### 1. 完善 || 备选规则

**当前问题**：`_getStringList` 中没有正确处理 `||` 操作符。

**原版行为**：依次尝试每个规则，返回第一个非空结果。

**修复位置**：`lib/analyzer/analyze_rule.dart` → `_getStringList`

```dart
// 当前实现只返回第一个匹配的规则结果
// 需要修改为：如果第一个规则返回空，尝试下一个

List<String> _getStringList(List<SourceRule> ruleList) {
  dynamic result = _content;
  if (result == null || ruleList.isEmpty) return [];

  // 处理 || 备用规则：如果第一个规则返回空列表，尝试下一个
  for (final sourceRule in ruleList) {
    _putRule(sourceRule.putMap);
    final ruleResult = _applyRuleList(result, sourceRule);
    if (ruleResult != null) {
      var finalResult = ruleResult;
      if (sourceRule.replaceRegex != null && finalResult is List) {
        finalResult = finalResult.map((e) => _replaceRegex(e.toString(), sourceRule)).toList();
      }
      if (finalResult is List && finalResult.isNotEmpty) {
        return finalResult.map((e) => e.toString()).toList();
      }
    }
  }

  return [];
}
```

**验证**：`$.data[*] || $.rows[*]` 应该返回第一个非空结果。

---

#### 2. 实现 && 连接规则

**当前问题**：`&&` 操作符未实现。

**原版行为**：分别执行每个规则，连接所有结果。

**实现位置**：`lib/analyzer/analyze_rule.dart` → `_getStringList`

```dart
// 示例：nameRule && authorRule
// 分别执行，连接所有结果

// 在 _getStringList 中添加：
if (ruleStr.contains('&&')) {
  final parts = ruleStr.split('&&');
  final allResults = <String>[];
  for (final part in parts) {
    final result = getStringList(part.trim());
    allResults.addAll(result);
  }
  return allResults;
}
```

**验证**：`$.name && $.author` 应该返回 `[name1, name2, author1, author2]`。

---

#### 3. 实现 %% 交错规则

**当前问题**：`%%` 操作符未实现。

**原版行为**：交替合并结果。

**实现位置**：`lib/analyzer/analyze_rule.dart` → `_getStringList`

```dart
// 示例：titles %% authors
// title1, author1, title2, author2, ...

// 在 _getStringList 中添加：
if (ruleStr.contains('%%')) {
  final parts = ruleStr.split('%%');
  final results = parts.map((p) => getStringList(p.trim())).toList();
  final maxLen = results.map((r) => r.length).reduce((a, b) => a > b ? a : b);
  final interleaved = <String>[];
  for (var i = 0; i < maxLen; i++) {
    for (final result in results) {
      if (i < result.length) {
        interleaved.add(result[i]);
      }
    }
  }
  return interleaved;
}
```

**验证**：`$.titles %% $.authors` 应该返回 `[title1, author1, title2, author2]`。

---

#### 4. 完善规则分割器

**当前问题**：`_splitSourceRule` 没有处理 `&&` 和 `%%` 操作符。

**原版行为**：在分割规则时，需要识别 `&&`、`||`、`%%` 操作符。

**修复位置**：`lib/analyzer/analyze_rule.dart` → `_splitSourceRule`

```dart
List<SourceRule> _splitSourceRule(String ruleStr) {
  // ... 现有代码 ...

  // 处理 && 连接规则
  if (ruleStr.contains('&&')) {
    final parts = ruleStr.split('&&');
    for (final part in parts) {
      final trimmed = part.trim();
      if (trimmed.isNotEmpty) {
        final partRules = _splitSourceRule(trimmed);
        rules.addAll(partRules);
      }
    }
    _ruleCache[ruleStr] = rules;
    return rules;
  }

  // 处理 %% 交错规则
  if (ruleStr.contains('%%')) {
    final parts = ruleStr.split('%%');
    for (final part in parts) {
      final trimmed = part.trim();
      if (trimmed.isNotEmpty) {
        final partRules = _splitSourceRule(trimmed);
        rules.addAll(partRules);
      }
    }
    _ruleCache[ruleStr] = rules;
    return rules;
  }

  // ... 现有代码 ...
}
```

---

### P2 - 增强功能（建议完成）

#### 5. 完善 @put / @get 变量存储

**当前问题**：`_variables` 存在但解析不完整。

**原版行为**：支持在规则中存储和获取变量。

**实现位置**：`lib/analyzer/analyze_rule.dart`

```dart
// 在 _applyRule 中添加：
if (rule.startsWith('@put:')) {
  final jsonStr = rule.substring(5);
  final Map<String, dynamic> vars = jsonDecode(jsonStr);
  vars.forEach((key, value) {
    _variables[key] = value.toString();
  });
  return _content; // 返回原内容，继续处理下一个规则
}

if (rule.startsWith('@get:')) {
  final key = rule.substring(5);
  return _variables[key] ?? '';
}
```

**验证**：`@put:{"key":"value"}` 后 `@get:key` 应该返回 `value`。

---

#### 6. 完善 JS 引擎上下文注入

**当前问题**：JS 引擎已注入 `result`、`baseUrl`、`book`、`chapter`，但缺少 `source`。

**原版行为**：注入所有上下文变量。

**修复位置**：`lib/analyzer/analyze_rule.dart` → `_evalJS`

```dart
// 在 _evalJS 中添加：
// 注入 source 对象
if (_sourceInfo.isNotEmpty) {
  final sourceJs = _sourceInfo.entries
      .map((e) => '${e.key}: "${_escapeJsString(e.value)}"')
      .join(', ');
  runtime.evaluate('var source = {$sourceJs};');
}
```

**需要添加**：
- `_sourceInfo` 字段
- `setSource(Map<String, String> sourceInfo)` 方法

---

#### 7. 完善 <js></js> 标签支持

**当前问题**：`_processJsTags` 已实现但可能有边界情况。

**原版行为**：支持 `<js>code</js>` 格式，代码中可以访问 `result` 变量。

**验证**：`<js>return result.toUpperCase()</js>` 应该将结果转为大写。

---

### P3 - 测试验证

#### 8. 建立规则测试集

**测试场景**：

| 场景 | 规则 | 预期 |
|------|------|------|
| JSONPath | `$.rows[*]` | 返回匹配列表 |
| 链式规则 | `$.id\n@js:buildUrl(result)` | 先提取 ID，再构建 URL |
| 备选规则 | `$.data \|\| $.rows` | 第一个非空 |
| 连接规则 | `$.name && $.author` | 连接两个结果 |
| 交错规则 | `$.titles %% $.authors` | 交替合并 |
| 模板语法 | `{{name}} - {{author}}` | 替换变量 |
| 嵌套对象 | `$.resourceName` | 自动检测嵌套路径 |

---

## 验收标准

- [ ] 支持 `||` 备选规则
- [ ] 支持 `&&` 连接规则
- [ ] 支持 `%%` 交错规则
- [ ] 支持 `@put` / `@get` 变量存储
- [ ] JS 引擎注入 `result`、`baseUrl`、`book`、`chapter`、`source` 上下文
- [ ] 支持 `<js></js>` 标签格式
- [ ] 完整的规则分割器
- [ ] 现有书源不受影响
- [ ] flutter analyze 通过
- [ ] 实际书源测试通过

---

## 实施顺序

1. **P1-1**：完善 `||` 备选规则（修复 `_getStringList`）
2. **P1-2**：实现 `&&` 连接规则
3. **P1-3**：实现 `%%` 交错规则
4. **P1-4**：完善规则分割器（处理 `&&` 和 `%%`）
5. **P2-5**：完善 `@put` / `@get` 变量存储
6. **P2-6**：完善 JS 引擎上下文注入
7. **P2-7**：完善 `<js></js>` 标签支持
8. **P3-8**：建立规则测试集

预计工作量：3-5 天

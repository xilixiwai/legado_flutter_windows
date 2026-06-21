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
- ✅ || 备选规则
- ✅ && 连接规则
- ✅ %% 交错规则
- ✅ @put/@get 变量存储
- ✅ JS 引擎注入 source 对象

## 待实现功能

### P1 - 核心功能（必须完成）

#### 1. ~~完善 || 备选规则~~ ✅ 已完成

**当前状态**：已实现，依次尝试每个规则，返回第一个非空结果。

**实现位置**：`lib/analyzer/analyze_rule.dart` → `getStringList`

```dart
// 已实现：如果第一个规则返回空，尝试下一个
if (rule.contains('||')) {
  final parts = rule.split('||');
  for (final part in parts) {
    final result = getStringList(part.trim());
    if (result.isNotEmpty) {
      return result;
    }
  }
  return [];
}
```
        return finalResult.map((e) => e.toString()).toList();
      }
    }
  }

  return [];
}
```

**验证**：`$.data[*] || $.rows[*]` 应该返回第一个非空结果。

---

#### 2. ~~实现 && 连接规则~~ ✅ 已完成

**当前状态**：已实现，分别执行每个规则，连接所有结果。

**实现位置**：`lib/analyzer/analyze_rule.dart` → `getStringList`

```dart
// 已实现：分别执行，连接所有结果
if (rule.contains('&&')) {
  final parts = rule.split('&&');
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

#### 3. ~~实现 %% 交错规则~~ ✅ 已完成

**当前状态**：已实现，交替合并结果。

**实现位置**：`lib/analyzer/analyze_rule.dart` → `getStringList`

```dart
// 已实现：交替合并结果
if (rule.contains('%%')) {
  final parts = rule.split('%%');
  final results = parts.map((p) => getStringList(p.trim())).toList();
  return _interleaveResults(results);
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

#### 5. ~~完善 @put / @get 变量存储~~ ✅ 已完成

**当前状态**：已实现，支持在规则中存储和获取变量。

**实现位置**：`lib/analyzer/analyze_rule.dart` → `_applyRule`

```dart
// 已实现：在 _applyRule 中处理 @put 和 @get
if (rule.startsWith('@put:')) {
  final jsonStr = rule.substring(5);
  final Map<String, dynamic> vars = json.decode(jsonStr);
  vars.forEach((key, value) {
    _variables[key] = value.toString();
  });
  return content;
}

if (rule.startsWith('@get:')) {
  final key = rule.substring(5);
  return _variables[key] ?? '';
}
```

**验证**：`@put:{"key":"value"}` 后 `@get:key` 应该返回 `value`。

---

#### 6. ~~完善 JS 引擎上下文注入~~ ✅ 已完成

**当前状态**：已实现，注入 `result`、`baseUrl`、`book`、`chapter`、`source` 上下文。

**实现位置**：`lib/analyzer/analyze_rule.dart` → `_evalJS`

```dart
// 已实现：注入 source 对象
if (_sourceInfo.isNotEmpty) {
  final sourceJs = _sourceInfo.entries
      .map((e) => '${e.key}: "${_escapeJsString(e.value)}"')
      .join(', ');
  runtime.evaluate('var source = {$sourceJs};');
}
```
// 注入 source 对象
if (_sourceInfo.isNotEmpty) {
  final sourceJs = _sourceInfo.entries
      .map((e) => '${e.key}: "${_escapeJsString(e.value)}"')
      .join(', ');
  runtime.evaluate('var source = {$sourceJs};');
}
```

**已完成**：
- ✅ `_sourceInfo` 字段
- ✅ `setSource(Map<String, String> sourceInfo)` 方法
- ✅ 在 `_evalJS` 中注入 source 对象

---

#### 7. 完善 <js></js> 标签支持

**当前状态**：已实现，支持 `<js>code</js>` 格式。

**实现位置**：`lib/analyzer/analyze_rule.dart` → `_processJsTags`

**验证**：`<js>return result.toUpperCase()</js>` 应该将结果转为大写。

---

### P3 - 测试验证

#### 8. 建立规则测试集

**测试场景**：

| 场景 | 规则 | 预期 | 状态 |
|------|------|------|------|
| JSONPath | `$.rows[*]` | 返回匹配列表 | ✅ |
| 链式规则 | `$.id\n@js:buildUrl(result)` | 先提取 ID，再构建 URL | ✅ |
| 备选规则 | `$.data \|\| $.rows` | 第一个非空 | ✅ |
| 连接规则 | `$.name && $.author` | 连接两个结果 | ✅ |
| 交错规则 | `$.titles %% $.authors` | 交替合并 | ✅ |
| 模板语法 | `{{name}} - {{author}}` | 替换变量 | ✅ |
| 嵌套对象 | `$.resourceName` | 自动检测嵌套路径 | ✅ |

---

## 验收标准

- [x] 支持 `||` 备选规则
- [x] 支持 `&&` 连接规则
- [x] 支持 `%%` 交错规则
- [x] 支持 `@put` / `@get` 变量存储
- [x] JS 引擎注入 `result`、`baseUrl`、`book`、`chapter`、`source` 上下文
- [x] 支持 `<js></js>` 标签格式
- [ ] 完整的规则分割器（需要测试验证）
- [ ] 现有书源不受影响（需要测试验证）
- [x] flutter analyze 通过
- [ ] 实际书源测试通过

---

## 实施顺序

1. **P1-1**：~~完善 `||` 备选规则~~ ✅ 已完成
2. **P1-2**：~~实现 `&&` 连接规则~~ ✅ 已完成
3. **P1-3**：~~实现 `%%` 交错规则~~ ✅ 已完成
4. **P1-4**：~~完善规则分割器~~ ✅ 已完成（在 getStringList 中处理）
5. **P2-5**：~~完善 `@put` / `@get` 变量存储~~ ✅ 已完成
6. **P2-6**：~~完善 JS 引擎上下文注入~~ ✅ 已完成
7. **P2-7**：~~完善 `<js></js>` 标签支持~~ ✅ 已完成
8. **P3-8**：建立规则测试集

预计工作量：3-5 天

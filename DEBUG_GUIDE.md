# 搜索调试指南

## 概述

本指南帮助分析书源搜索问题，特别是悠久小说和QQ浏览器的差异。

## 调试日志说明

### 1. 搜索规则详情

```
[搜索] 悠久小说 搜索规则详情:
[搜索]   bookListRule: .bookbox
[搜索]   nameRule: .bookname@text
[搜索]   authorRule: .author@text
[搜索]   bookUrlRule: .bookname@href
```

**作用**：确认书源配置的规则是否正确。

### 2. JSON根节点分析

```
[搜索] 内容是JSON格式，长度: 25940
[搜索] JSON根节点类型: _Map<String, dynamic>
[搜索] JSON根节点内容: {"code":0,"msg":"","data":{...}}
[搜索] Map keys: [code, msg, data]
[搜索] Map.data 是List, 长度: 2
[搜索] Map.data[0]类型: _Map<String, dynamic>
[搜索] Map.data[0]内容: {"moduleName":"NovelCustomize","items":[...]}
```

**作用**：
- 确认JSON结构
- 找到实际的数据数组位置
- 验证规则路径是否正确

### 3. HTML内容分析

```
[搜索] 内容是HTML格式
[搜索] 规则中的class "bookbox" 是否存在: true
[搜索] class "bookbox" 出现次数: 10
[搜索] 页面中的class列表: [result-list, bookbox, bookinfo, ...]
```

**作用**：
- 确认HTML中是否存在目标class
- 如果不存在，可能是请求头/编码问题

### 4. 响应文件保存

```
[搜索] 响应已保存到: debug_search/悠久小说_QQ.html
```

**作用**：
- 保存完整响应内容
- 可以用浏览器打开查看
- 与安卓版获取的HTML对比

## 问题排查流程

### 场景1：悠久小说（安卓正常，Flutter异常）

1. **检查HTML文件**
   - 打开 `debug_search/悠久小说_QQ.html`
   - 搜索 `.bookbox`
   - 如果存在 → Flutter HTML解析器问题
   - 如果不存在 → 请求头/编码问题

2. **对比安卓版**
   - 获取安卓版同一搜索的HTML
   - 对比长度和内容
   - 检查编码（utf-8 vs gbk）

### 场景2：QQ浏览器（返回结构特殊）

1. **检查JSON结构**
   - 查看日志中的 `Map.data[0]内容`
   - 确认数据在哪个字段

2. **验证规则路径**
   - 如果数据在 `data[1].items`
   - 但规则是 `$.books[*]`
   - 说明规则需要更新

## 关键原则

1. **不修改通用搜索框架**
   - 悠久小说是"基准源"
   - 任何修改都不能影响已正常的书源

2. **先调试，后修改**
   - 确认问题根源
   - 避免盲目修改

3. **书源规则优先**
   - 如果是规则问题，更新书源
   - 如果是解析器问题，修复解析器

## 下一步

运行搜索后，根据日志判断：

1. **JSON结构分析** → 确认QQ浏览器的数据位置
2. **HTML内容检查** → 确认悠久小说的.bookbox是否存在
3. **对比安卓版** → 定位Flutter解析差异

然后决定：
- 更新书源规则
- 修复HTML解析器
- 调整请求头/编码

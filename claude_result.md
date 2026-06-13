## 状态: 成功

## 修复设置面板 + 添加字体样式开关

### 修改文件

**lib/ui/reader/read_page.dart**

改动：
1. **优化实时预览性能**
   - `onConfigPreview` 只更新配置，不触发重新分页
   - 重新分页延迟到关闭面板时 (`onConfigSaved`) 才执行
   - 避免拖动滑块时频繁重新分页导致卡顿

2. **添加「启用字体样式」开关**
   - `_SettingsPanelState` 新增 `_enableTextStyles` 字段
   - `_buildConfig()` 包含 `enableTextStyles` 参数
   - 设置面板中添加开关 UI

### 效果
- 拖动滑块时只更新颜色/间距等轻量属性，正文流畅响应
- 关闭面板时才执行重新分页等重操作
- 「启用字体样式」开关可控制是否解析 `**粗体**` `*斜体*` 标记

## 输出:

```
Building Windows application...                                    33.7s
√ Built build\windows\x64\runner\Release\legado_windows.exe
```

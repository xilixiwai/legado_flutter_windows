# 光汐三业务页隔离验收

在本隔离工作树运行 `pwsh -File tool/optical_business/run_development.ps1`。入口只启动 `build/optical-business/native-release/legado_windows.exe`，工作目录固定为 `build/optical-business/native-sandbox/`；沙箱内初始化11本书、60书源、24订阅源及独立偏好。`fixture.invalid` 是不联网的展示数据；发现网络内容需真人在正式书源另行验收。

同条件真实 Flutter 组件图在 `build/optical-business/before/` 与 `after/`，比较结果在 `evidence/legacy-comparison-final.json`；`-Verify save`、`-Verify restore` 用于隔离 EXE 的主题保存及重启恢复，运行后自动退出。`-ResetAppearance` 仅将此沙箱外观重置为光汐浅色。不要用主目录 BAT 验收这个开发版。

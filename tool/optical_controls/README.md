# 光汐控件校准隔离验证

在本隔离工作树根目录运行，不要在主工作区构建或覆盖正式产物。

~~~powershell
pwsh -NoProfile -File tool/liquid_integration/flutter_isolated.ps1 test --no-pub test/ui/theme/optical_business_test.dart test/ui/book_source_edit_page_test.dart test/config/app_version_test.dart
pwsh -NoProfile -File tool/liquid_integration/flutter_isolated.ps1 test --no-pub tool/optical_business/render_test.dart --dart-define=BUSINESS_STAGE=material-control-after
python tool/optical_business/compare_controls.py
~~~

前图使用 c9605027 产品代码与本轮同一渲染脚本生成，输出 material-control-before；不要覆盖原始前图。清单含尺寸、DPR、文字缩放、输入填充及SHA。比较脚本报告全部精确差异；最大1级且不超过16像素仅作为抗锯齿容差，非“逐像素相同”。

独立开发EXE在 build/optical-controls/native-release/，使用：

~~~powershell
pwsh -NoProfile -File tool/optical_controls/run_development.ps1
# 仅重置本轮合成沙箱外观到浅色
pwsh -NoProfile -File tool/optical_controls/run_development.ps1 -ResetAppearance
~~~

-Verify save 与 -Verify restore 是生产API沙箱进程验证，不等于真人桌面输入验收。新产物以 tool/optical_business/native_main.dart 构建，复用生产主入口、Provider、DAO，合成60书源/24订阅；仅有专用标记目录可运行。

短报告：docs/liquid-theme-research/optical-controls/REPORT.md。测试、构建、像素差分、EXE哈希、保护及Git备份终态：build/optical-controls/evidence/。本地PNG/日志不混入Git。

# 光汐 V1 最后主要页面 · 1.0.103+199

从隔离工作树根目录运行：

~~~powershell
pwsh -NoProfile -File tool/optical_final/run_development.ps1
~~~

只启动 build/optical-final/native-release/legado_windows.exe；工作目录、DB、偏好、封面缓存、日志全部在 build/optical-final/native-sandbox。无需更改日常BAT。第一次默认光汐浅色；之后保留沙箱选择，-ResetAppearance仅重置该沙箱外观。

发现页搜索“山海”，使用“光汐最终验收 · 本机合成书源”，可检查12条真实搜索结果、长标题详情、240项目录、正文侧栏和阅读设置。数据由仅绑定127.0.0.1:43987的开发服务器提供；端口占用时不继续启动。正文为合成样本，不能代替用户真实书籍的最终验收。

自动验证（各次最多60秒、进程自行退出）：

~~~powershell
pwsh -NoProfile -File tool/optical_final/run_development.ps1 -Verify fixture
pwsh -NoProfile -File tool/optical_final/run_development.ps1 -Verify drawer
pwsh -NoProfile -File tool/optical_final/run_development.ps1 -Verify save
pwsh -NoProfile -File tool/optical_final/run_development.ps1 -Verify restore
~~~

截图使用真实Flutter生产组件与内存数据边界：

- build/optical-final/evidence/comparison-light.jpg、comparison-dark.jpg：主要前后对照。
- build/optical-final/after/：四页浅深、窄窗125%、真实书源URL四状态、下拉状态与搜索命中。manifest.json记录尺寸、DPR、文字缩放和哈希；补充交互图见对应interaction测试。
- build/optical-final/evidence/pixel-comparison.json：旧四主题64组无像素变化。
- build/optical-final/evidence/regression-comparison.json：已有页面/书架98组、输入几何46组回归。归档原图只读引用，不复制整套历史。

重跑入口：tool/optical_final/render_test.dart、interaction_test.dart（FINAL_EVIDENCE=true时才输出图片）；默认全量只执行test/ui/theme/optical_final_test.dart的功能断言。普通测试不重复生成图片。正式目录、主工作区和真实数据不用于本工具。

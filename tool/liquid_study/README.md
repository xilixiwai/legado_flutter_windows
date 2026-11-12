# 光汐 V2：独立 Flutter 书架样板

共同起点 `0e7f6a14 / 1.0.96+192`；V1 `fff580e / 1.0.97+193`；V2 构建号 `1.0.98+194`。
本目录不接入正式 `main()`。导航仅表达当前书架的空间关系；点击书卡进入多选，
搜索、在线/本地筛选、排序、全选、Escape、Ctrl+F 在内存工作。没有持久化、
网络请求、后台更新、主题切换动画或声音。不得用本样板覆盖日常运行目录。

从本独立工作树根目录运行：

```powershell
& tool/liquid_study/flutter_isolated.ps1 pub get
& tool/liquid_study/flutter_isolated.ps1 build windows --release --no-pub --dart-define=LIQUID_STUDY_OUTPUT=build/liquid-study-v2 -t tool/liquid_study/main.dart
& tool/liquid_study/run_study.ps1
```

底部比较栏切换三方案和浅深外观，不包含在导出图片中。F8 导出当前书架；
`& tool/liquid_study/run_study.ps1 -CaptureAll` 导出三方案浅深正常/多选共 12 张。
V2 构建输出 `build/liquid-study-v2/native/`，JSON 记录实际视口、DPR、像素、书目数和选择状态。
窗口外框设为 1280×870 logical；本机真实内容区 1265⅓×794⅔，DPR 1.5。

```powershell
& tool/liquid_study/flutter_isolated.ps1 test --no-pub test/ui/bookshelf/liquid_study_test.dart test/config/app_version_test.dart
& tool/liquid_study/flutter_isolated.ps1 test --no-pub --dart-define=LIQUID_STUDY_OUTPUT=build/liquid-study-v2 tool/liquid_study/render_test.dart
```

渲染测试另外生成 1280×800@2x 的三方案正常/悬停/多选原图与局部，
以及导航局部、640×720@1.5x 窄窗、浅深宽/窄窗的 150%DPI+125%文字及滚动。
Windows 系统字体只在测试引擎中显式加载；
Roboto 的中文缺字由同一份系统微软雅黑文件作为别名补齐，不修改书籍文本。
GLM 的悬停为原绘制器 `hoverIndex=0`，DeepSeek/Codex 使用真实鼠标事件。

`comparison_surfaces.dart` 冻结既有绘制逻辑，而非启动旧版二进制；GLM 搜索/筛选
仍是原渲染适配器。DeepSeek 的既有未提交文件不受本分支改动。详见 `provenance.json`。
11 本真实书目只含展示字段，7 张缓存封面+4 张既有 EPUB 副本内嵌封面；
所有方案共享相同原始字节，加载前校验 SHA256。未复制书籍凑数量，未修导入元数据。

全量测试的基线限制：新 Git 工作树将 TXT 样本检出为 LF，既有近距合并阈值
会将 296 字节的章节间隔合并，产生两项失败；原 Windows 工作区同文本为 CRLF，
该间隔为 300 字节。复核时只将**隔离工作树**的
`test/fixtures/sample_chapters.txt` 换行恢复为 CRLF，未改文字/解析器/断言，
Git 规范化 blob 不变。该条件下全量 1575/21；LF 原失败日志保留。
可在测试前用 Python 对该文件执行 `p.write_bytes(p.read_bytes().replace(b'\r\n',b'\n').replace(b'\n',b'\r\n'))`。
不应把该基线问题记为本次 UI 修复，也不能声称任意换行条件下全量全绿。

V2 先运行 `package_v2_evidence.py --freeze-v1`，验证 V1 原始 PNG 与旧矩阵 SHA256 相同并冻结副本；
完成 V2 渲染后运行 `package_v2_evidence.py`，输出 `docs/liquid-theme-research/codex-optical-study-v2/`。
整页同像素 JPEG96；局部 PNG 原样复制；前后对照只外加标签和等比例缩小。
V2 原始 PNG、日志、保护快照在 `build/liquid-study-v2/`；V1 的 `build/liquid-study/` 与原报告保留。
保护脚本支持 `--output build/liquid-study-v2/evidence`，结束时同参数追加 `verify`。
不传 LIQUID_STUDY_OUTPUT 时沿用旧输出路径，重现 V1 应先检出 `fff580e` 到另外的隔离工作树，不能覆盖本轮证据。

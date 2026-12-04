# 版本管理与发布准则

本项目使用 Flutter 版本字段和语义化版本规则管理 Windows 发布物。唯一的打包版本来源是 `pubspec.yaml`：

```yaml
version: MAJOR.MINOR.PATCH+BUILD
```

当前源码版本以 [`pubspec.yaml`](../pubspec.yaml) 和 [`lib/config/app_version.dart`](../lib/config/app_version.dart) 为准；已验证的日常运行版本、交付状态及二者差异见 [`WORK_LOG.md`](WORK_LOG.md)，不能据源码版本认定运行产物已更新。

## 版本字段规则

- `MAJOR`：仅在发生不兼容的数据、设置、书源格式或用户操作变更时递增。`1.0.0` 也表示首个正式稳定版。
- `MINOR`：新增一组面向用户的完整能力时递增，例如新增一种阅读内容类型、独立阅读模式或完整同步能力。
- `PATCH`：修复兼容性、稳定性、性能或既有功能缺陷时递增。
- `BUILD`：每一次合入 `master` 的**代码类**可交付修改递增，必须为正整数且持续递增——包括功能、修复、测试、影响行为的依赖或配置变更。**纯文档修改（文档、流程说明、注释，不含任何代码与用户可见文案）不递增版本号**，但必须在 [`WORK_LOG.md`](WORK_LOG.md) 交付记录中新增条目并标注"无版本号"。

从 `1.0.0` 开始，正式发布使用 **Stable** 标识；兼容性、稳定性和性能修复在当前 MAJOR.MINOR 版本线上递增 PATCH，新增完整能力时按上述规则递增 MINOR，BUILD 持续递增。

## 每次修改的必做步骤

1. 决定本次属于功能、修复、兼容性变更、发布文档变更还是纯文档变更。
2. 代码类变更（功能/修复/测试/影响行为的依赖或配置）：按上述规则修改 `pubspec.yaml` 的版本；**纯文档变更跳过版本号**。
3. 代码类变更需同步修改 `lib/config/app_version.dart`，使 `semanticVersion`、`buildNumber` 和发布阶段匹配。
4. 代码类变更在根目录 `CHANGELOG.md` 增加本版本条目，记录用户可感知的变更、兼容性风险或已知限制；纯文档变更只写 [`WORK_LOG.md`](WORK_LOG.md)。
5. 代码类变更执行 `flutter test test/config/app_version_test.dart`，确保打包版本与界面展示版本一致；再按改动范围执行分析和功能测试。
6. 完成中文本地提交，推送按 [`DEVELOPMENT_LOOP.md`](DEVELOPMENT_LOOP.md) 的现行交付流程与任务授权执行；准备正式分发时，再按发布授权创建并推送对应 Git 标签，例如 `v1.0.0+96`。
7. 暂存按明确文件清单执行；同一文件混有原有内容时使用部分暂存并核对暂存 diff。禁止 `git add -A`（会把工作区中无关的未跟踪文件一并纳入提交）。

不得只修改关于页文案，也不得只修改 `pubspec.yaml`；两者不一致会导致安装包属性与界面显示不同。

## 1.0.0 正式版准入条件（已达成）

达到以下全部条件后发布正式版。本项目延续 Beta 阶段连续递增的构建号，因此首个正式版为 `1.0.0+96`：

### 1. 核心功能验收

- 小说书源的搜索、发现、详情、目录、正文、缓存与阅读进度，在代表性书源上完成手工回归。
- 漫画源的发现、详情、目录、图片正文与缓存流程完成手工回归。
- 本地 TXT/EPUB 导入、目录识别、阅读、书签和进度恢复可用。
- 书源编辑器可完整回显、编辑和保存搜索、发现、详情、目录、正文等规则，且不会覆盖未展示的扩展字段。
- 阅读器翻页、中央菜单、长按文本选择、复制、目录跳转、TTS、书签和阅读设置通过专项回归。
- 数据备份、恢复、数据库迁移和升级后书架刷新完成验证。

### 2. 稳定性与质量门槛

- 没有已知的 P0/P1 阻断问题；P2 问题必须有明确记录和可接受的绕行方式。
- `dart analyze lib` 无 error；`flutter test` 全量通过。
- Windows Release 构建成功，并在干净环境完成启动、导入书源、打开书籍、退出重启的冒烟测试。
- 代表性长正文、连续翻页/滚动和批量缓存不出现“软件未响应”、持续卡死或明显的数据丢失。

### 3. 发布完整性

- `CHANGELOG.md` 记录正式版的新增能力、修复和已知限制。
- Git 标签 `v1.0.0+96` 已指向已验证、已推送的 `master` 提交。
- 安装包版本、应用“关于”页、`pubspec.yaml` 和发布说明的版本完全一致。

正式版发布后，新增完整能力递增 MINOR，兼容性、稳定性和性能修复递增 PATCH，BUILD 始终连续递增。

## 对外分发

分发形态是**绿色版 zip**：解压即用，数据放在程序目录旁边，卸载就是删目录。发布到 Gitee Release，由仓库镜像同步到 GitHub。

### 为什么不能直接压缩产物目录

应用把可写数据放在**当前工作目录**下（`lib/utils/path_utils.dart` 的 `projectRoot = Directory.current.path`）。只要在产物目录里运行过一次，就会留下：

| 路径 | 内容 |
| --- | --- |
| `data\legado.db` | 书架、书源、阅读进度、Cookie |
| `data\legado_private.db` | 隐私模式资料库 |
| `book_cache\` | 章节正文与封面缓存（`private\` 为隐私模式） |
| `logs\` | 运行日志，含开发机的绝对路径 |
| `data\temp_progress.json` / `data\temp_progress_private.json` | 公共 / 私密临时阅读进度 |

同目录的 `legado_overlay_poc.exe` 是当前 LyricsOverlay 使用的伴生程序，CMake 将其作为运行目标安装，必须随包保留。根 `native_assets.json` 是含构建机绝对路径的旧中间产物，打包时排除；保留实际运行资源 `data/flutter_assets/NativeAssetsManifest.json`。

直接压缩会把开发机的阅读记录和真实路径一起发出去。

### 打包步骤

```powershell
flutter build windows --release
pwsh -File scripts\package_release.ps1
```

开发候选使用 `pwsh -File scripts\package_release.ps1 -OutputDir build/candidate`，未经用户确认不得写入正式版 `dist/`。隔离打包回归使用 `python scripts/test_package_release.py`，合成敏感数据仅写入临时目录，不污染真实 Release。

产出 `dist\legado-windows-<版本>-x64.zip`，并打印 SHA256。脚本从产物目录复制副本再清理，不改动原目录，可反复运行。

脚本做三件事：剔除上表所有运行痕迹与无关产物；把 `LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md`、`README.md` 放进包里；打包前自检。

**自检按白名单执行**——顶层只允许产物文件和随包文档，多出任何东西就报错退出（退出码 1），不产出 zip。这条规则是有来由的：早先版本只按 `.db`/`.log` 后缀排查，漏掉了空的 `book_cache\` 目录；枚举已知的坏东西永远会漏，白名单不会。

zip 名里的 `+` 换成 `-`（部分下载器对 `+` 处理有问题）。版本号取自 exe 内嵌的 `FileVersion`，而不是读 `pubspec.yaml`——这样 zip 名必然和用户在「关于」页看到的一致，避免改了版本号但忘记重新编译就打包。若两者不一致，脚本会警告。

### 发布前确认

- `dart analyze lib` 无 error，`flutter test` 全量通过。
- 版本号在 `pubspec.yaml`、`lib/config/app_version.dart`、exe 内嵌属性三处一致（`flutter test test/config/app_version_test.dart` 覆盖前两处，打包脚本核对第三处）。
- **从解压后的干净目录启动一次**，确认能起窗口、自建 `data\legado.db`、日志无报错。产物目录里能跑不代表包能跑：那里可能残留着依赖文件。
- 代码里不能出现开发机的真实路径。界面上的提示文字尤其容易漏——它对所有用户可见。检查：`grep -rn "BigModel\|C:\\\\Users" lib/`
- Git 标签 `vX.Y.Z+BUILD` 已推送，指向已验证的 `master` 提交。

### 清理后构建需要先修 PATH

`flutter clean` 会删掉 `third_party/flutter_tts` 依赖的 NuGet 包。该插件的 `windows/CMakeLists.txt` 用 `find_program(NUGET_EXE NAMES nuget)` 在 `PATH` 里查找 `nuget.exe`，而仓库根目录那份不在 `PATH` 上，于是报：

```
CMake Error: nuget.exe not found. Please install it.
Unable to generate build files
```

清理后构建前把仓库根目录加进 `PATH`（在仓库根目录执行）：

```bash
export PATH="$(pwd):$PATH"   # Git Bash
flutter build windows --release
```

增量构建不受影响，只有 `flutter clean` 之后需要这一步。

### 产物目录不会自动清理旧文件

`flutter build` 只写入新产物，不删除已不再需要的旧文件。移除一个带原生库的依赖后，它的 DLL 会**继续留在** `build\windows\x64\runner\Release\` 里，跟着打进 zip。

判断产物是否真的瘦下来，必须 `flutter clean` 后重新构建再比对。移除 sherpa-onnx 时就撞到过：增量构建的输出里 `onnxruntime.dll` 和 `sherpa-onnx-c-api.dll` 仍在，看着像没生效。

### TTS 的默认行为

TTS 只有两种引擎：**系统语音**（`TtsEngineMode.local`，默认）和**在线引擎**（用户自行添加的 HTTP TTS 书源）。都不需要模型文件，发布包开箱可用。

sherpa-onnx 离线高音质引擎已于 `1.0.34+130` 移除（音质不达标，且在 Windows 上因 DLL 的 C API 与 Dart 封装不匹配而从未真正执行）。若将来重新引入同类引擎，注意两点：原生库会显著增大发布包（当时是 26.3 MB 对 18.6 MB）；模型路径是用户本机的绝对路径，不能写进任何随包分发的文件或界面提示文字里。

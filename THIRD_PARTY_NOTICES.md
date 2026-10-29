# 第三方许可证声明

本仓库包含下列以源码形式内嵌的第三方组件。发布源代码或二进制时，应保留其原始许可证文件和版权声明。

## webview_windows

- 路径：`third_party/webview_windows`
- 版权：Copyright (c) 2021 Niklas Schulze
- 许可证：BSD 3-Clause License
- 完整文本：[third_party/webview_windows/LICENSE](third_party/webview_windows/LICENSE)

## edge-tts（算法移植）

- 出处：[rany2/edge-tts](https://github.com/rany2/edge-tts) 7.3.0，`src/edge_tts/drm.py`
- 版权：Copyright (c) rany2 及贡献者
- 许可证：GNU Lesser General Public License v3.0（LGPL-3.0）
- 使用方式：**Dart 语言移植**，未内嵌其源码文件。位置为 `lib/model/online_tts_service.dart` 中标注「Sec-MS-GEC v2 的摘要算法」的独立区块，用于生成微软 Edge 在线语音合成所需的 `Sec-MS-GEC` 令牌（改造版 SHA-256 + CS64 混合摘要）。
- 许可证兼容性：LGPL-3.0 可并入 GPL-3.0-or-later 作品，本项目整体按 GPL-3.0-or-later 分发。
- 取用版本：`edge-tts==7.3.0`（首个采用 v2 令牌方案的发行版）。

其余 Flutter/Dart 依赖由 `pubspec.yaml` 与 `pubspec.lock` 声明并在构建时解析。新增或升级依赖前，应核对其许可证与 GPL-3.0-or-later 的兼容性；若将依赖源码、二进制或许可证文本内嵌进发布物，必须同时附带对应的版权和许可证声明。

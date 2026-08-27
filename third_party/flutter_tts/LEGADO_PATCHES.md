# Legado Windows 补丁记录

上游包：`flutter_tts` 4.2.5（MIT，见 `LICENSE`）
挂载方式：`pubspec.yaml` 的 `dependencies` 直接写 `path: third_party/flutter_tts`
（不同于 `webview_windows` 走 `dependency_overrides`——那个包在 pub 上有同名依赖要盖掉，这个没有）

> 本目录是**改过的**上游副本。不要直接换成 pub 上的新版本，会静默丢掉下面的补丁。
>
> 第三方文件里的注释**保持纯 ASCII**：中文注释在代码页 936 下触发 C4819，
> 而本工程把警告当作错误。加 BOM 能过，但依赖 BOM 不被工具剥掉太脆。

## 补丁清单

### ① 空指针崩溃：`awaitSpeakCompletion` 下先 stop 再 speak（2026-08-04）

`awaitSpeakCompletion(true)` 配置下，如果在第一次 `speak()` 之前调 `stop()`，
上游代码会解引用一个空的 `speakResult` 原生指针，**直接终止 Windows 进程**。

这份副本只在真有待完成的 result 时才去完成它，完成/取消后清空指针，
并捕获 WinRT 合成失败、通过 `speak.onError` 报回 Dart。

### ② 完成通知不再跨线程发往 Dart（2026-08-27）

朗读时引擎打出警告：

```
The 'flutter_tts' channel sent a message from native to Flutter on a
non-platform thread ... may result in data loss or crashes
```

原生插件在后台线程上直接调了平台通道，两处越线：

- **WinRT 路径**（桌面实际编译的分支）：`MediaPlayer.MediaEnded` 回调在 WinRT 后台线程
  触发，里面直接 `InvokeMethod("speak.onComplete")` 并完成 `MethodResult`；
  `asyncSpeak` 的 catch 块同样越线——`co_await` 之后协程在线程池线程上恢复。
- **SAPI 路径**：`RegisterWaitForSingleObject` 的 `onCompletion` / `setResult` 跑在
  线程池线程上。该分支桌面构建不编译，一并修但**无法编译验证**。

改为排队后 `PostMessage` 给插件自建的 message-only 窗口，其窗口过程由平台线程的
消息循环派发。拿不到句柄时退化为就地执行——丢掉通知会让 `awaitSpeakCompletion` 永久挂住。

**没有用 `RegisterTopLevelWindowProcDelegate`**：它只看得到发给顶层窗口的消息，而
registrar 的 `GetNativeWindow()` 是承载 Flutter 视图的子窗口。按那个思路写的两版都让
朗读永远不结束，新增的集成测试抓住了这两次回归。

## 已知风险

- **②的验证边界**：集成测试确认投递链路是通的（`speak` 会返回、`onComplete` 能收到），
  但那行警告由 `shell.cc` 的 `FML_LOG` 输出、测试框架不转发，
  **警告是否真的消失未能自动化确认**，需实际朗读一次比对控制台。
- **SAPI 分支未编译验证**：②在 SAPI 路径上的改动跟着 WinRT 路径一起改了，
  但桌面构建走不到那里，编译器没检查过。
- **上游没有对应 PR**：①②都是本地补丁，合并上游新版时得手工重放。

# QuickJS执行保护可行性评估

日期：2026-11-27，Asia/Hong_Kong（UTC+08:00）。本轮为纯文档交付，无版本号。

## 优先级更新（2026-11-27，用户要求先判断必要性）

本报告保留技术事实与条件方案，**QuickJS完整业务worker不进入近期实现安排**。当前有合成死循环与静态覆盖缺口证据，缺少本次用户实际使用中卡死的样本和频率依据；它们不能独立证明高成本架构改造值得立即投入。后续只有在明确使用阻断、可信严重风险或具体新需求出现后，再比较局部处理、支持边界与完整隔离的成本收益。下文“优先验证worker”仅表示在确实需要完整任务有界终止这一目标下的方案比较，不是当前排期或自动续接授权。当前优先完成254收尾并验证已有主要使用流程。

## 结论与本轮完成范围

**当前产品尚没有可靠的脚本执行超时保护。** flutter_js暴露的timeout字段未被现有Windows bridge消费，当前DLL也没有安装interrupt的导出。不能在Dart侧补一个Timer或外接FFI后宣称解决同步native卡住的问题。

进一步静态核查发现：即便给本轮固定参考的2021-03-27引擎接入官方`JS_SetInterruptHandler`，该版本的regexp执行也不轮询handler，阻塞宿主回调同样不能被它抢占。因此，**以“整个规则任务可有界终止”为目标时，优先验证父进程监督的完整业务worker**；native deadline仅保留为合作式、有限覆盖的局部保护候选。worker方案仍须通过实际Windows原型与成本测试，本报告不认定它已经接入或一定满足兼容要求。

本轮完成当前DLL/ABI、Dart执行边界、原生参考许可/构建条件和两类方案的评估；未改产品、测试、依赖或版本，未替换DLL，未构建或运行下载的引擎源码，未启动真实阅读器。没有新原型或新性能实测。

## 基线与证据可信度

唯一开发树为`build/codex-liquid-study / master`，开工HEAD为`dec8622e41a250a31fccf9656cb57c14b005beb4`，最后已提交产品为`1.0.157+253`。现有254的13项未提交改动保留；源码和日常EXE实际为`1.0.158+254`。

证据目录为`build/task-tmp/quickjs-budget-20261127/`（ignored，不随Git提交）。其中`opening.json`留存原13项内容哈希、395项产品/原生输入、511个保护路径、双库只读快照、32个日常运行文件、设置/BAT和根工作区状态；`reference/source-manifest.json`留存官方固定源码来源与逐文件哈希；`static-audit.json`记录本轮静态核查；文档与收尾核查分别落在`documentation-checks.json`、`verification-summary.json`及`git-delivery.json`，实际生成与退出状态以文件为准。

| 依据 | 本轮能确认什么 | 不能据此确认什么 |
| --- | --- | --- |
| 当前本地文件/PE导出/源码静态读取 | DLL身份、ABI缺失、调用入口与异常路径 | 有效中断耗时、引擎吞吐、所有业务兼容 |
| 2026-11-21留存监督探针 | 旧DLL在指定循环下未自行结束，18.42秒后被外部监督器结束 | 本轮重测成功，或所有脚本都在同样时长卡住 |
| 固定官方引擎源码 | 轮询位置、regexp缺口、异常标记与构建依赖 | 当前预编译DLL与公开源逐字节对应 |
| 254的preflight/产物记录与本轮哈希复核 | 395输入、候选/日常32文件及旧253差异备份仍一致 | 缺失日志的测试、最终门禁与BAT验收已完成 |

254既有文字记载71项通过，但目前证据目录没有对应完整命令、退出码与结果日志；零字节`red-webbook.log`不能用作红测依据。本轮沙箱补测未得到结果，取消后两处临时旧源码已恢复到全部395项preflight哈希。随后两次提权自动审批超时，均未启动命令；没有改换等价命令绕过。本轮另已完成source-rule清单结构校验（1640行、0错误），不能替代行为验证；254仍需专项/严格分析/版本回归的可信记录、原完整门禁、原BAT两次正常启停、运行保护/空间终检和独立Git收尾。现有Release指纹一致，补验前无需重复构建或同步。

## 当前DLL和公开bridge

当前Pub缓存、开发Release与日常Release中的`quickjs_c_bridge.dll`均为677,376字节，SHA256：

`e2051274a1d7599d131d45b96c7cc53519a9009bf43a802b922f73031d3d3b4b`

PE共65个导出，可见`jsNewRuntime`、`jsEval`、`jsCall`、`jsExecutePendingJob`和`jsSetMaxStackSize`；没有`JS_SetInterruptHandler`、`JS_SetMemoryLimit`或`jsSetMemoryLimit`。Dart FFI声明了内存限制setter，不代表现有DLL提供该符号。不能从当前导出拿到官方API并安全安装中断钩子。

flutter_js 0.8.7的`quickjs/ffi.dart:205–210`向`jsNewRuntime`传channel与timeout；Windows工厂`flutter_js.dart:38–39`并未传递extraArgs中的timeout。其README所指公开桥接固定提交为[abner/quickjs-c-bridge 7204d9bf](https://github.com/abner/quickjs-c-bridge/tree/7204d9bf1afbe0550d51d7decdcce398b2c22e1a)，[创建函数](https://github.com/abner/quickjs-c-bridge/blob/7204d9bf1afbe0550d51d7decdcce398b2c22e1a/cxx/libfastdev_quickjs_runtime.cpp#L386)实际仅定义`jsNewRuntime(JSChannel channel)`，没有timeout参数。现有机器码观察与历史失败探针支持该参数无效；公开源与预编译DLL之间缺可复现构建证明，不能等同。

历史`build/task-tmp/jslib-20261121/runtime_scope_probe_test.dart:139–150`直接使用`QuickJsRuntime2(timeout:100)`执行`while(true){}`；`native-timeout-only-probe-result.json`记录exitCode124、supervisorTimeout=true、18.42秒。外部结束是测试兜底，不能计为产品中断成功。本轮复用该记录，未重跑死循环。

flutter_js的Windows CMake仅安装预编译DLL，没有提供可复现原生编译链。上述公开C++桥接仓库在所读固定树中未找到仓库LICENSE，GitHub元数据license=null，桥接文件也没有许可头；不能因其嵌入MIT引擎便推定包装层同为MIT并复制/fork分发。后续需取得明确许可或自行实现所需桥接，另审查二进制来源与分发说明。

## 官方引擎能中断的范围

仅为解决本次具体问题，固定参考[Bellard QuickJS 2021-03-27](https://github.com/bellard/quickjs/tree/b5e62895c619d4ffc75c9d822c8d85f1ece77e5b)，commit为`b5e62895c619d4ffc75c9d822c8d85f1ece77e5b`，没有主动跟踪Legado上游或整仓克隆。共15个未修改参考文件（含C/头文件、VERSION和LICENSE），合计2,201,218字节，逐项校验Git blob SHA1与SHA256，manifest状态complete/errors=[]。所留源码是静态审查子集，未包含libbf.c/h，不是完整可构建源码包。

[官方LICENSE](https://github.com/bellard/quickjs/blob/b5e62895c619d4ffc75c9d822c8d85f1ece77e5b/LICENSE)为Fabrice Bellard、Charlie Gordon（2017–2021）的MIT许可；LICENSE SHA256为`f41baf09eef895d468d18c23055d74f711e4b8b2641cef279b5d71285c07bfe8`，quickjs.c为`04ebe6847dab4b4739bdfd8d05ec751d26dd997a72ce10b9a7292416d4e7a084`。生成的Unicode表也在这份官方树与许可内。未下载无明确许可的bridge来编译或移植。

- [`quickjs.c:6773–6794`](https://github.com/bellard/quickjs/blob/b5e62895c619d4ffc75c9d822c8d85f1ece77e5b/quickjs.c#L6773)按计数轮询interrupt handler，计数阈值10000；这个数是轮询计数，不是毫秒或每10000条任意native指令。返回非零时构造`InternalError("interrupted")`并标记uncatchable；解释器异常展开跳过常规catch。循环的实际停止延迟仍需动态验证。
- uncatchable不等于bridge的持续取消状态：`JS_GetException`会清pending exception，`JS_ResetUncatchableError`可以清标记，promise reaction路径还会取异常再调用reject。bridge须自行保持“本轮已超限”，直到最外层native调用退栈；不能仅检查一次`isError`便允许后续求值/pending jobs继续。
- [`libregexp.c:2102`](https://github.com/bellard/quickjs/blob/b5e62895c619d4ffc75c9d822c8d85f1ece77e5b/libregexp.c#L2102)的执行主循环及递归量词路径未轮询interrupt；`lre_check_stack_overflow`位于正则编译路径且仅检查栈，不能当作时间预算。因此装上官方handler也不能承诺有界停止所有正则任务。
- 同步宿主回调、阻塞文件/网络调用、大型内建操作及内存分配各有边界，不能由VM字节码轮询推定覆盖。native时钟检查必须在C/C++中执行，采用单调时间，不回调Dart、不在handler中释放runtime；内存上限、OOM和进程崩溃需独立验证。
- libbf内部未审计，参考子集没有`libbf.c/h`，不能称这15份文件是完整产品构建输入。可见BigInt/BigFloat wrapper直接调用其运算，但这不足以判断整个库的中断覆盖；不启用CONFIG_BIGNUM的纯循环原型又会改变BigInt支持，不能作为产品兼容证据。

当前本机可定位MSVC 14.51和Windows SDK 10.0.26100.0，已查PATH及常见目录未定位clang/gcc。固定官方源码有`sys/time.h`、GNU builtins/attributes、computed goto等适配项；DIRECT_DISPATCH虽有标准switch分支，源码会重定义其开关，不能只传`-DDIRECT_DISPATCH=0`就推定配置可靠。`quickjs.c:72–74`在非EMSCRIPTEN时自行定义CONFIG_ATOMICS，省略编译参数或定义成0都不能关闭相关`#ifdef`中的pthread依赖；伪装EMSCRIPTEN还会关闭栈检测。本轮没有把静态阻断写成一次实际编译失败，也未为制造原型引入工具链/广泛移植。**评估停在构建前**；后续原生实验先解决许可明确、可复现的Windows构建来源，不能直接复制不明许可的已有Windows适配。

## 必须覆盖的本项目执行边界

| 业务/阶段 | 当前位置 | 对执行保护的约束 |
| --- | --- | --- |
| 普通与库runtime创建 | [js_runtime.dart](../lib/analyzer/js_runtime.dart) 97–107 | 两种runtime均须受控，工厂timeout不能算保证 |
| 求值与结果转换 | 同文件142–172 | evaluate、getter/toString/JSON转换也可能执行用户代码 |
| 库初始化、globals、prelude与清理 | 同文件176、211、486起 | 库顶层代码和finish/clearGlobals也不能遗漏 |
| source库归属与复用 | 同文件523起；[source_js_binding.dart](../lib/analyzer/source_js_binding.dart) 26 | 保持sourceKey/cacheKey/generation、Zone、闭包及源间隔离 |
| 同步嵌套bridge | [analyze_rule.dart](../lib/analyzer/analyze_rule.dart) 1061起 | rule handler可再入解析，内层继承最早截止时间，不能重置整份预算 |
| HTTP脚本重放 | [js_http_script.dart](../lib/analyzer/js_http_script.dart) 19–94 | 最多6个取数轮次、batch最多4并发；HTTP按请求缓存，任意JS/本地副作用并非恰好一次 |
| 原生调用/pending jobs | flutter_js的ffi.dart、quickjs_runtime2.dart、object.dart | jsCall和pending jobs也执行JS；jobs当前排空没有任务级有界保证 |

现有库池空闲最多4、活跃嵌套最多8，同源嵌套持有独立realm。active失效只标记退休，不能在native栈内销毁；lease释放后回收是必须保留的所有权合同。超限runtime退栈后应丢弃，跳过会再次运行JS的清理并释放host对象/handler，不再入池。

目前多个消费者会吞普通错误、回退或重跑：`JsRuntime.evaluate:142–161`返回null；`AnalyzeRule._evalJS:1048–1057`进入简单JS fallback，嵌套rule handler也catch；`legado_url_parser.dart:589–596`返回空；`explore_url_item.dart:143–169`改包装再求值，之后还可能退回AnalyzeRule；`JsHttpScript.run:71–76`返回null。**预算耗尽、取消、worker崩溃必须使用独立任务错误贯穿这些入口**，禁止落入普通fallback、HTTP重放或成功空结果缓存。

## 两类方案与下一实施选择

| 方案 | 能保留/解决 | 必须承担的工作与局限 | 本轮判断 |
| --- | --- | --- | --- |
| 兼容bridge中的native deadline | 同步解析与FFI调用、现有realm/闭包可延续；轮询到的JS可退出 | 许可与可复现编译、deadline/持续取消状态、全入口异常传播；regexp/阻塞host仍有无界缺口，堆限制另验 | 适用于明确范围的局部保护实验，不能宣称完整任务硬超时 |
| 父进程监督完整业务worker | 父进程可结束自己拥有的worker，使VM/native卡住与崩溃隔离到子进程 | 业务任务异步化、IPC、源会话/闭包生命周期、数据归属、进程成本、清理与错误UI | 若要求整个任务可终止，优先独立原型验证；尚未实施 |

worker不能只包`evaluate()`。一次任务至少涵盖库准备/初始化、解析、JS及其同步bridge、结果转换和清理；现有同步bridge与嵌套调用在worker内部保留。Dart handler、DB连接、native指针和闭包不能跨进程传递，`Pointer.fromFunction`回调也不能搬到另一线程调用原isolate。

最小协议需有taskId、sourceKey/revision、取消generation、deadline、请求类型与结构化有尺寸上限的输入/结果。持久化由父进程按仍有效的任务归属提交；父进程代理异步网络时也要校验任务、响应归属和取消状态，桥接同步语义如何保留须在设计中实际解决，不能靠阻塞主isolate等IPC来冒充响应性。父进程超期只结束自己持有且核对身份的worker，拒收迟到消息并取消关联在途网络。

终止worker不能撤销已经发送的POST、完成的外部操作或已提交状态，自动重试也不保证副作用恰好一次。任务会话需说明源编辑/刷新后旧worker如何退休；每次新建进程会改变库初始化一次与闭包计数语义，常驻worker则要处理源归属、版本失效、内存和崩溃恢复。冷启动、暖执行、峰值/闲置内存未测，不能先定一源一进程或无限保活。

## 后续原型验收与停止条件

先做测试自有输入/目录与父子进程的隔离原型，不更换日常DLL，不使用真实书籍/库/登录状态。固定Windows工具链、原生/包版本、输入指纹、命令、开始结束时间、退出码、父子PID、超期原因、资源清理与测量方法；外部supervisor作为测试安全兜底，不能计为被测native budget成功。

1. **停止范围**：JS纯循环、try/catch后继续循环、库顶层循环、嵌套rule调用、结果getter/toString/序列化、pending jobs、长正则与阻塞host分开用例。在每个用例中证明父进程持续响应，期限后只终止本任务自有worker；native局部方案则明确哪些用例本身能返回、哪些只能由监督器终止。
2. **任务归属**：主动取消、源编辑换revision、页面退出、worker崩溃和连续任务后，迟到结果不落库/不更新UI；无残留handler/active lease/孤儿进程。新的正常任务可以成功，不复用已污染realm。
3. **真实业务回环**：经生产解析链固定token→POST、嵌套rule和错误传播，独立服务器计数验证请求次数；记录取消前已发送的副作用，禁止把“客户端不再接受结果”写成“请求未发生”。保留既有6轮和4并发合同。
4. **兼容基线**：复用`test/analyzer/source_js_runtime_test.dart`与`test/analyzer/js_http_script_test.dart`中的源间隔离、库闭包、嵌套、active失效及网络重放断言，并增加上述任务错误不fallback、不空缓存的生产入口反例。测试路径以当前仓库为准，实施时需重新冻结输入。
5. **成本与接入**：同一正常/失败样本分别测冷启动和暖执行延迟、内存、worker数量及结果尺寸限制，再定生命周期。原型通过后才做独立产品版本、相关严格分析/全量门禁、Windows构建和日常运行验证；GUI或真人长测按实际触及链路补充。

若许可/原生构建来源不明确、同步bridge无法在worker内保留、父进程仍阻塞、进程/状态归属不成立或兼容成本明显过高，停止本原型并报告具体反例，不在同批扩大为全引擎或全业务重构。原型通过前，能力清单与产品说明不得标为“脚本超时/隔离已解决”。

## 交付与资源

本轮拟只提交本报告和WORK_LOG、NEXT_STAGE_PLAN中的新增评估内容，不混入既有254改动；不递增版本、不写CHANGELOG，不fetch/push，远端沿用用户手动。原13项内容、395产品输入、真实双库/缓存/设置、BAT/dist、32运行文件和根工作区须在Git前后核对；记录最终Git范围、原差异保留结果与空间，不能以“工作树全干净”掩盖254仍在进行。

评估文档已完成，Git尚未完成：精确3文档补丁通过`git apply --cached --check`；实际暂存先因沙箱共享索引只读失败，随后两次自动审批超时，均未启动命令。当前索引为空、HEAD保持开工值，没有新提交。补丁保存为证据目录的`assessment-only.patch`，具体阻断记录在`git-approval-timeouts.json`和`git-delivery.json`；没有用临时替换文档或其它等价Git命令绕过。后续在审批可用时先重新核对原254与文档指纹，再部分暂存、中文本地提交。

参考落地后实测项目4,919,058,232分配字节、0读取错误，低于5,000,000,000字节上限；最终空间与本轮增量以收尾JSON为准。参考包约2.2MB，连同小清单/快照保留供后续固定原型使用，预计总证据≤5MB；无需完整clone、额外工作树、Bundle、构建或截图，实际截图0。调查与历史等待累计耗时未知，不能用文件mtime或提交间隔推算。

# 书源兼容能力矩阵

> **完整盘点入口**：[`source-rules/ANDROID_CAPABILITIES.md`](source-rules/ANDROID_CAPABILITIES.md) 逐项列有限规则语法、字段、URL选项、JS签名、继承/主要返回对象及业务消费者；同目录 `android-capabilities.json` 保存固定源码哈希、参考版本差异、基线/当前状态与后续实施计划。1640是来源条目，291是含两端源码和依赖成员的清单条目，均非独立功能数；任意JVM类及无限返回对象图不是封闭全集。

> **最近一次语义复核：2026-11-21，1.0.111+207。** 下列是有对应回归证据的覆盖及明确边界，不是“全部 Android 书源兼容”证明。7月清单和8月复核仅覆盖当时列出的13项，不能推出只剩一个缺口。后续状态更新逐项底表和本页，旧审计保留历史事实。

## 207轮能力盘点与实际补缺

- **PARSE-003/006/009/015/022/024/138**：补直接 `$[`、绝对XPath文档根查询并保留既有 `./`、`.` 上下文；多段JS/混合选择器按阶段执行并保留可JSON序列化值；JS内逻辑运算不再当选择器组合符；模板单次求值后继续替换/非空URL补全/后续JS，整段变量不再当CSS。
- **JSONPath取值**：确定路径数组逐项、嵌套Map/List用JSON；非确定路径单命中数组保留嵌套。Kotlin/Jayway探针分别确认直接null为空、数组内null字符串化，未把错误测试预期当产品缺陷。union、属性名及其他方言仍为partial。
- **RSS-020**：Android `ruleNextPage` 导入接通内存DAO与回环HTTP分页，保留桌面字段优先、旧别名回退与显式空串关闭。相关334项通过；最后XPath/管线改动另由57项定点回归覆盖（有重叠），不叠加当独立测试数。
- 全表仅006和RSS-020限定语义升为有回归证据；其余本轮受影响项仍列partial。jsLib方案已保存在JSON `implementationPlans`：先证明作用域隔离/只初始化一次，再接内嵌或顺序远程库、编辑失效和各业务入口，不做每次prepend的伪支持。
- 结构门禁 `python scripts/check_source_rule_inventory.py` 核对ID、声明索引和新证据行范围；不代替行为测试。固定Android源码及本机依赖探针不是Android设备差分；本轮未联网导入用户源、未做GUI验收。

## 206轮复核依据与已补齐项（历史）

只读对照项目外归档 `2026-11-13/history/docs/reference-sources/` 下的 `legado-jingshiro`（`ae1c1622a9c7986f1877cb95725de2ed3a345f65`）和 `legado-with-MD3`（`f5c45b7f7101e339b7740b50d11eb62577523c19`）。依据是 `AnalyzeRule/AnalyzeByJSoup/AnalyzeByJSonPath/AnalyzeUrl` 及 `JsExtensions/JsEncodeUtils` 的具体行为，Windows侧使用既有解析器、QuickJS、回环HTTP和生产发现/详情解析链验证；**没有运行Android实机差分，不能把固定源码预期称为双端实测**。未直接移植其代码、未新增依赖。

| 已复现的问题 | 本次实现与验证入口 |
| --- | --- |
| 普通 `nth-child` 数字计数/公式不完整 | `css_selector.dart` 复用位置匹配器，按元素一基计数，含逆序、首末、only、否定和An+B；`android_css_child_parity_test.dart`，原type选择器回归保留 |
| 属性/JSON filter内组合符被拆开；首段列表阻断后续JS | `analyze_rule.dart` 使用平衡分割及列表阶段推进；`android_rule_flow_parity_test.dart` |
| 捕获组替换为字面量；`###`误在整页匹配；纯替换失效 | 同上，覆盖 `$0/$n/${name}`、先选择后首匹配、当前内容替换；含普通scalar多节点换行与CSS URL仍取首项 |
| 字面模板重算为CSS、空值阻断备选 | 同上，覆盖 `{{book.name}}` 及空模板后备规则 |
| XPath `@href` 返回元素文本；JSON根数组被包装、missing返回`[null]` | `analyze_by_xpath/jsonpath.dart`；`android_backend_parity_test.dart`；旧 `$._root` 别名保留 |
| 中文/二进制编解码及摘要语义错误，AES原接口为空 | `js_codec_bridge.dart`、`js_symmetric_bridge.dart`，由 `JsRuntime` 注册；真实QuickJS、UTF8/GBK、Base64 flags、二进制、摘要/HMAC及AES固定向量测试 |
| URL选项存在但目录/正文未消费；详情直接原始GET | `model/analyze_url.dart` 消费bodyJs/type、HEAD、默认form；`book_info.dart`接统一解析，保留原bookUrl身份；`android_url_parity_test.dart`回环请求验证 |
| GBK关键词先按UTF8转义 | `legado_url_parser.dart`按声明编码关键词/query/form并保留已有`%xx`；显式Content-Type优先级对齐固定Android实现 |

`android_rule_chain_parity_test.dart` 将JSON根数组/空路径备选、XPath属性URL和JS中文解码串入生产发现解析链。新增测试是本轮故障回归，不代表穷尽CSS、XPath、JSONPath和JVM语法组合。完整命令、失败前后结果及计时在 `build/task-tmp/android-rule-parity-20261120/`，最终汇总见本版WORK_LOG。

## 尚未完整对齐及未实测边界

- **规则阶段**：DOM支持的 `@webjs:` 仍缺；多段JS已补可JSON序列化阶段值，但不能保留Rhino/DOM/函数身份。模板的替换/非空URL/续段已测，统一HTML解码、空URL/重定向及列表模板换行仍未全部对齐。JSoup扩展伪类没有完整差分覆盖，XPath孤立表格/XML/混合属性元素union、无点相对语法、正则默认dotAll仍有差异。不能因同名解析器已存在而标成全兼容。
- **执行环境**：`jsLib`只有字段存取、无生产loader/运行消费者；订阅WebView的导入/导航桥不等于Android的java/source/cache/Promise宿主桥。完整继承对象接口、平台/JVM反射边界及两参考差异逐行保留，不因静态声明数量推定使用频率。
- **网络阶段**：URL脚本HTTP与完整source方法、`java.get/post/connect/head` 的Response对象、`ajaxAll`对象语义仍不完整；搜索/发现独立路径的options.proxy/type、POST+WebView、重定向后的业务解析基准尚未统一。`bodyJs`仅为最多6轮的请求缓存重放，适合稳定依赖链，不等同同步执行；带随机URL、时间戳、持续本地副作用的脚本仍有限制。
- **工具API**：编解码/加密桥只覆盖 `JsRuntime`入口，WebView自建java对象不在覆盖内。AES仅CBC/ECB及PKCS5/7/NoPadding、16/24/32字节key；null随机key、缺IV、其他模式/算法显式拒绝。RSA/DES/签名、字体/文件/平台API等不在本次实现范围。字符集依赖现有codec，不能将GBK别名当作完整GB18030支持。
- **平台/检测**：WebView2原生资源拦截与按源代理仍有历史限制；扫描器静态状态没有据此批量改成“支持”。缺乏失败样例或本机无法等价运行的项保留未验证，不伪造通过。

## 各模块实现位置与注意事项

| 模块 | 源项目能力 | 实现说明与注意事项 |
| --- | --- | --- |
| URL 解析 | `{{}}` 模板、`<js>`、`@js:`、分页选择器、URL option JSON | 已统一到 `LegadoUrlParser`。遇到新 option 时补测试 |
| 响应处理 | `bodyJs` | 常规AnalyzeUrl及WebBook均有消费；执行策略仍不同，有界重放限制见上节 |
| JS HTTP | `java.ajax/get/post/ajaxAll` | 字符串响应/缓存桥；不能当作Android完整Response对象接口 |
| 发现页 | JSON、多行 `title::url`、`pushUI/newUrl/newButton/newToggle/newSelect/newTitle/newText` | 转成 `ExploreUrlItem` 条目。表单型动态 UI 仍需补渲染器 |
| WebView | `webView: true` | 加载页面 HTML、`webViewDelayTime`、等安全验证与脚本后 DOM 稳定。失败会回退普通请求（`1.0.14+110`） |
| WebView 脚本 | `webJs` | 加载后执行；返回字符串或 Promise 结果作为响应内容，只改 DOM 时等稳定后重读 HTML |
| WebView 资源嗅探 | `sourceRegex` + 动态资源 | 静态响应匹配 + DOM/`srcset`/脚本样式文本/performance 提示/劫持 `fetch` 与 `XHR`（`web_view_loader.dart:959-1024`）。**缺 `WebResourceRequested` 原生拦截，见审计「真缺口」** |
| 登录 | `loginUrl/loginUi/loginCheckJs` | WebView 登录存 Cookie、`loginUi` 表单、`source.login()`、多轮 JS 请求、`loginHeader` 回写。`loginCheckJs` 判定走 `SourceLoginCheckEvaluator`，已接四条请求路径加登录页 |
| Cookie | CookieJar、`java.getCookie/putCookie` | 走 `SourceCookieStore`，经 `CookieDao` 持久化。**新增 Cookie 写入路径必须统一走它** |
| 变量 | `getVariable/putVariable/getVariables` | 走 `SourceVariableStore`，经 `BookSourceDao` 持久化。**新规则入口需调 `setSource`** 才会自动加载和保存 |
| Args | `getArgs/saveArgs` | 走 `SourceArgsStore`，经 `CacheDao` 持久化。同样需要 `setSource` |
| infoMap | 动态发现页 `infoMap.get/put/save` | 走 `SourceInfoMapStore`，经 `CacheDao` 持久化。需继续走 `ExploreUrlItem` |
| 规则变量 | `@put/@get`、`{{...}}` 动态补齐 | `analyze_rule.dart:479-508`。**新规则入口需统一走 `AnalyzeRule`** |
| 单源代理 | `header` 内 `proxy` | Dio 全链路已应用。**WebView2 的代理是环境级的，不支持按源切换**——这是平台限制不是缺口，详见审计 |
| 导入协议 | `yuedu://booksource/importonline`、`legado://booksource/importonline` | `SourceImportLinkResolver`。确保 WebView 导航委托统一拦截 |

四个 store 都在 `lib/utils/` 下（`source_cookie_store.dart`、`source_variable_store.dart`、`source_args_store.dart`、`source_info_map_store.dart`），不在 `lib/model/`。

## 扫描器

`SourceCompatibilityScanner` 静态扫描单个 `BookSource` 的规则字段，输出用到的兼容能力、所属模块、支持状态、命中字段位置和修复建议。

**它的状态值也冻在 2026-07-11，不要用它判断开发进度**，原因和已知偏差见审计文档「关于 `SourceCompatibilityScanner` 的状态值」一节。它是给用户扫单个书源的运行时功能，状态偏保守只会多提示。

后续可以把扫描器接到书源列表或书源编辑页，批量找出高风险书源。

## 待办

按具体失败样例和用户收益排期，不能将本列表解释为全部剩余缺口：

1. **明确未完整对齐项**：以本页边界为底稿；先写失败回归，再核对具体Android行为与Windows消费链，不再仅以函数/字段存在判定支持。
2. **扫描器 34 项状态值对齐代码**：独立一件活，需同步改 `test/model/source_compatibility/source_compatibility_scanner_test.dart` 的逐项断言。
3. **`WebResourceRequested` 原生拦截**：真缺口，但目前无具体书源反馈。建议等真实报错再动，届时有明确验收标准。

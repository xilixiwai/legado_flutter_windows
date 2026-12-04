# 书源兼容能力矩阵

> **完整盘点入口**：[`source-rules/ANDROID_CAPABILITIES.md`](source-rules/ANDROID_CAPABILITIES.md) 逐项列有限规则语法、字段、URL选项、JS签名、继承/主要返回对象及业务消费者；同目录 `android-capabilities.json` 保存固定源码哈希、参考版本差异、基线/当前状态与后续实施计划。1640是来源条目，291是含两端源码和依赖成员的清单条目，均非独立功能数；任意JVM类及无限返回对象图不是封闭全集。

> **最近一次语义复核：2026-11-27，1.0.158+254。** 下列逐批列出已验证范围与明确边界；运行同步和Git终态以WORK_LOG及任务证据为准。7月清单和8月复核仅覆盖当时列出的13项，不能推出只剩一个缺口。后续状态更新逐项底表和本页，旧审计保留历史事实。

## 254轮：普通 HTTP 响应的 GB18030 四字节字符

- 普通书源发现入口`WebBook`与共享`AnalyzeUrl`响应解码器将`gb18030`明确分流到已有纯Dart `Gb18030Decoder`；`gbk`/`gb2312`继续走原`GbkCodec`。AnalyzeUrl的订阅Provider消费者共用该修复。
- 同一独立字节夹具在修复前经搜索发现、AnalyzeUrl和订阅Provider三条HTTP回环均将`𠀀`替换；修复后含ASCII前后缀、传统GBK字符与扩展字符的生产链回归通过。相关业务/请求和本地TXT解码回归共71项通过，版本测试与严格`lib`分析通过。
- 这不是外网书源或Android设备验收；解码器保留历史GBK一/二字节映射，四字节BMP映射基于本地Windows CP54936范围，并不声称GB18030各修订版逐项一致。媒体、传统RssService、WebView解码和QuickJS charset仍是独立入口。

## 235轮：订阅分类 WebView 首次请求

- 真实入口为ArticleListPage选择分类/刷新→异步共享库上下文→请求准备→WebView2首次顶层导航。分类URL及源请求头可读取同源jsLib；GET/POST、分类头覆盖源头、持久登录头、显式Content-Type和POST正文一起传入独立loadRequest通道。普通GET无额外请求头/正文时继续loadUrl。
- POST复用既有JSON/XML/表单准备，UTF-8正文和GBK表单百分号编码沿用现有策略，不把响应charset当成浏览器解码设置。Cookie由既有CDP setCookies在首次导航前写入浏览器配置文件，User-Agent走WebView设置，不作为普通自定义头发送；Cookie可能用于该配置文件后续同域浏览，不能宣称单次请求或按源隔离。
- WebView2请求API仅允许GET/POST；HEAD、URL/源级代理、retry、bodyJs、type和浏览器管理头在导航前明确拒绝。带自定义头或正文的loadRequest在活动首次导航期间临时安装顶层Document的WebResourceRequested守卫：跨origin请求发送前返回本地403，并映射RedirectFailed供页面重试。同origin302保留适用头并由浏览器转GET；iframe/frame及普通资源走原浏览器路径，导航结束移除守卫，不建立通用资源执行器。
- 真实WebView2回环29项全部通过，runtimeErrors为空：原始POST正文18字节UTF-8、MIME/头覆盖/首次Cookie、同origin302转GET、跨origin302/307/308零目标服务器请求、阻断后重试、普通GET旧loadUrl及Cookie-only跨host不带Cookie均已核验。页面共享库/生命周期/错误重试与MethodChannel回归通过，完整2280通过/22环境跳过/0失败、严格分析0问题；Release、运行同步和Git终态见WORK_LOG与`build/task-tmp/subscription-webview-request-235-20261125/`。未验证外网实源、Android设备差分或真人实源。
- 相关RSS/URL条目保留既有状态和历史证据。URL-028特指Android的HTTP预请求后交HTML策略，仍未移植；订阅分类使用Windows直接POST替代路径，普通书籍WebView不由本批补齐。下一独立优先项是合法Unicode正文完整性，传统RSS整合继续以阻断样本评估。

## 234轮：订阅动态分类

- 打开订阅源时异步执行sortUrl的@js:/<js>，支持脚本完成值或return返回“名称::地址”文本，继承jsLib、当前source/variable、Cookie开关、登录头和源限流；静态分类直接拆分，不初始化无关库。
- 复用JsHttpScript/AnalyzeUrl完成有界依赖HTTP，token后单次POST、concurrentRate=1无死锁；非空有效脚本结果可作为失败HTTP的自定义回退，HTTP错误导致空分类时明确失败，不静默请求首页。显式空成功结果保留默认源地址。
- 分类文本按&&/换行分隔时保护JSON/模板/转义字符，保留POST body、headers及分页模板，解析相对地址。当前页保留一次生成结果，切换标签/刷新已选分类不重跑；重新打开读取当前源和库，无磁盘分类结果缓存。
- 页面展示分类加载/错误状态，错误可重试且保留登录入口；离开页面后异步完成不更新已释放页面。新增12项Provider/HTTP/QuickJS和3项真实页面回归，相关9文件89项通过，严格分析0问题。
- 版本`1.0.138+234`。RSS-016/008/009/010/011保持partial；对象/数组分类结果、任意source/DOM方法、header脚本内HTTP和WebView中的URL脚本执行未宣称覆盖，未验外网真实源/Android设备。固定归档合同仅参考，无代码移植；最终证据见WORK_LOG与本批任务目录。

## 233轮：订阅动态分页与兼容目标澄清

- “Android响应对象”是历史参考实现的HTTP结果接口名称，用于书源脚本读取正文、状态、头和最终地址；本项目按真实书源需要实现可观察行为，不以完整复刻Android/JVM对象为独立目标或交付条件。
- PAGE分页复用现有URL求值器，按准备后的URL/method/POST body/显式headers判重。页码算式、整段URL JS、option js和header游标可进入后续页；hasMore不执行脚本，准备过程只运行一次。
- 常量结果、URL片段变化和GET重定向回环会终止；无脚本静态Feed保持立即终止，动态重复在点击加载并求值后终止且不发重复HTTP。失败请求不提前记为成功，同页可重试；刷新会重置已加载请求。
- 新增12项真实Provider/HTTP/QuickJS和1项ArticleListPage加载更多回归。首轮10项2过8败、fragment边界11过1败；相关12文件119过1败，定位静态bodyJs重复链接回归，修复后5文件50项全通过。版本`1.0.137+233`，未改变能力状态总数，不能据此称全部书源兼容。
- 下一批动态分类独立推进；传统RSS入口整合及其他脚本方法由具体阻断样本驱动。本批未验外网真实源、Android设备差分或真人实源。

## 232轮：订阅登录响应替换与HTTP错误恢复

- 订阅列表、分页和正文的loginCheck返回现有connect/ajaxAll响应时，正文、最终URL、状态码和响应头一起替换；相对链接/下一页/正文缓存使用恢复后的结果。没有返回替代响应时沿用原响应和Windows布尔门控。
- 实际HTTP错误可进入配置好的检查脚本，只有2xx恢复结果才允许解析；false、脚本异常、非法对象、重放耗尽或未恢复HTTP错误均阻止入库/缓存。主HTTP错误不执行bodyJs或retry；transport失败沿用原重试并抛出，不合成Android的500响应。
- 复用JsHttpScript有界重放和AnalyzeUrl请求；共享库/源字段可见，源并发1无死锁，token后POST一次。辅助请求使用最新自动Cookie而非主请求快照，显式Cookie仍优先；关闭Cookie不自动收发。任意JS状态写入仍可能随重放重复。
- 输入result.body/url保留Windows字符串属性，补code/message/headers/isSuccessful/callTime方法；返回connect响应沿用body()/url()读面。完整JVM属性方法双用、raw/errorBody/source.login/状态方法、传统RSS检查和外网/Android差分仍待，相关项保持partial。
- 新增20项真实Provider/HTTP/QuickJS测试；相关16文件177项及后续Cookie修复5文件60项通过。版本`1.0.136+232`，最终全量、构建、日常同步和Git证据见WORK_LOG与`build/task-tmp/subscription-login-232-20261123/`。

## 231轮：订阅响应选项消费

- 列表、分页和正文共用AnalyzeUrl既有响应解码及bodyJs执行器：显式charset优先于HTTP头与HTML meta，非null type（包括空串）返回原始小写hex并跳过bodyJs；规则列表和默认Feed均在转换后解析。
- URL脚本/请求头只准备一次，transport retry复用请求，耗尽报告失败；HTTP错误保留订阅既有拒绝策略，不自动重试或用bodyJs恢复。bodyJs异常保留原文、显式空字符串有效，转换后再执行布尔登录门控。
- 辅助HTTP继承最终响应基址、代理和Cookie开关，复用父源限流名额；真实token→单次POST、concurrentRate=1及禁用Cookie收发通过。共享库/源字段仍可用；有界重放可重复JS副作用，不宣称与Android同步JS完全等价。
- 新增14项Provider/QuickJS/真实HTTP回归，11文件129项相关回归通过。两项早期type夹具曾错误选择JSON列表形态，改用现有HTML元素合同后验证；不是为测试调整产品parser。完整loginCheck响应替换、HTTP错误恢复、WebView与传统RSS入口仍待。版本`1.0.135+231`，全量/Release/日常同步/Git详见WORK_LOG和`build/task-tmp/subscription-response-231-20261123/`。

## 230轮：订阅 URL 请求选项贯通

- `URL-038` 从未实现改为部分实现：订阅的导入/静态分类、页面刷新、列表/同地址POST分页和正文消费GET/POST/HEAD、body、headers、请求charset及proxy；嵌套和URL编码JSON保留。复用现有解析/编码/HTTP上下文，URL头大小写不敏感覆盖源头，显式Content-Type保留原始body。
- `RSS-001/016`：为保留既有数据库身份，源地址选项存入默认分类，显式分类优先；旧导入已被丢弃的选项需重新导入。浏览器仍使用纯地址，HTTP解析传完整配置。
- 12项真实HTTP/Provider/QuickJS及2项页面回归覆盖POST分页/详情缓存、Cookie与代理优先、GBK表单、XML/嵌套配置和共享库单次执行；11文件115项专项和严格分析通过。分页预检查不执行脚本，支持已有字面page占位符；任意算式/动态JS分页判重另待。URL JS目前沿用显式return合同。
- `URL-038`继续保持部分实现：响应charset、type、bodyJs、retry和完整WebView选项未接，传统RssService仍是独立入口；完整loginCheck响应替换/错误HTTP恢复、动态source/DOM和双端实测仍待。下一批先补响应处理，再登录响应合同；不声称所有RSS请求完全兼容。
- 版本 `1.0.134+230`，全量/Release/日常同步和Git终态见WORK_LOG及 `build/task-tmp/subscription-options-230-20261123/`。

## 229轮：订阅响应的布尔登录检查

- `RSS-014`：订阅列表、分页与正文在解析前执行现有 Windows 布尔登录检查；需要登录或脚本异常时阻止错误内容入库/缓存，分页失败仍可重试，成功后清除旧错误。
- `RSS-008/BASE-006`：登录适配补传 jsLib，检查读取最新订阅源字段及重定向最终 URL，同源库函数可用。6项生产入口回环覆盖拒绝/恢复、缓存、库/变量、重定向、未配置及脚本错误；12文件69项相关回归通过。
- 这是有限 Windows 合同。Android 的 StrResponse 返回替换、HTTP错误响应检查、脚本内HTTP、完整source方法及传统RSS检查尚未完成，三项仍为partial。只参考固定jingshiro@ae1c1622 Rss.kt:45-75的检查时机，无代码移植，Android设备差分/外网真实源未验。
- 本轮另按用户截图修复原生标题栏与应用外观同步。日常版本、原生API/视觉验证边界及全量/Git结果见 WORK_LOG 和 `build/task-tmp/frame-login-229-20261123/`。下一批先补请求URL选项与完整登录响应语义，复用订阅页的既有列表/详情入口。

## 228轮：默认 Feed 接入现有订阅消费者

- `RSS-019/020/025/026`：列表规则为空时识别RSS/RDF/Atom，复用现有文章列表、详情规则、正文缓存及显式分页规则；空Feed不抽取频道元数据中的广告链接。显式列表规则优先，正文规则存在时不把Feed摘要提前当成完整正文缓存。
- 传统RSS与订阅默认解析共享相对文章/图片链接及嵌套xml:base；Atom优先HTML alternate链接，跳过只有self/enclosure的条目。列表、下一页及正文规则采用重定向最终地址，分页记录原始及最终地址防止回环。
- 实际入口为订阅页的“切换到解析模式”→“刷新”，组件回环已验；保留原有网页默认模式。9项服务/Provider回归及1项页面回归，8文件75项专项通过，新增详情多跳重定向另由本轮全量覆盖。原生WebView/外网真实源/Android设备差分未验。
- 固定参考jingshiro@ae1c1622 RssParserByRule.kt:39-42仅用于空列表规则采用默认XML的原则，无代码移植。默认Feed搭配显式正文/分页、XML Base/Atom链接策略是限定Windows行为，不宣称全等。台账状态保持原限定等级。
- 纠正后续方向：复用已存在的订阅规则表/详情/分页，避免再给传统RSS建立重复系统；传统RSS页面仍是固定XML和外部打开。下一批RSS请求URL选项/loginCheckJs，入口整合及完整source/DOM另立范围。日常同步、全量/Release/Git证据见WORK_LOG与`build/task-tmp/rss-default-228-20261123/`。

## 227轮：规则订阅请求前共享库与 Cookie 门控

- `RSS-008/011`、`BASE-006/012`、`ENV-001`：订阅列表、分页、正文在请求前进入源库上下文，header读取最新source字段/variable，与后续字段/分页/正文规则复用库。Provider刷新→分页→正文入库与缓存、远程库顺序、并发源隔离和失败阻断/重试均有真实QuickJS/HTTP回归。
- `RSS-009/010`：Cookie开关传递到Dio，禁用自动共享/登录Cookie及响应保存，保留显式Cookie和其它登录头；大小写不敏感合并且显式源头优先。复用按源限流，每次HTTP在finally关闭临时客户端。完整Cookie协议/WebView仍未实现。
- 新增8项行为红测全部失败；修后10文件56项专项通过，严格分析0问题。固定参考jingshiro@ae1c1622 Rss.kt:35-79,98-144及BaseSource.kt:104-130；保留Windows按源隔离/显式头优先策略，所有相关行仍partial。
- 下一批聚焦传统固定XML字段规则、详情和分页的实际消费者，完整source方法、URL选项/header内HTTP和WebView DOM由真实阻断样本排序。日常程序同步、数据库升级核验及全量/Release/Git结果见WORK_LOG与`build/task-tmp/subscription-context-227-20261123/`；外网真实源和Android设备差分未做。

## 226轮：传统 RSS 共享库与请求头上下文

- `RSS-008/011`、`BASE-006/012`、`ENV-001`：传统Feed刷新先准备jsLib再执行JSON/整段JS/模板请求头，传入数据库中最新source字段/variable，使用现有按源隔离和有序远程库执行器。库下载/初始化失败在Feed HTTP前报告，修正后重试；文章仍按固定XML解析并入库。
- 9项新增Provider真实HTTP行为回归修前均失败；修后含旧RSS/XML、共享库、请求头、限流和版本测试10文件84项通过。`RSS-009/010`只补既有Cookie/登录头/限流回归证据；源限流约束服务放行时刻，不能将Dio主机队列后的网络到达间隔视为等价。
- 固定jingshiro@ae1c1622 Rss.kt:35-79、BaseSource.kt:104-130作为源上下文及动态头预期；按源隔离、行格式/模板头沿用Windows策略。以上均维持partial：没有新增source方法桥、header内HTTP、URL请求选项或传统XML字段/详情/分页规则。
- 下一批先补规则驱动订阅列表/分页/正文**请求前**的jsLib/source上下文（其解析阶段已有库），再评估传统XML规则消费者。Android设备差分、外网真实源、真人Windows验收仍未做。全量/隔离Release/Git终态见本轮WORK_LOG与`build/task-tmp/rss-context-226-20261123/`。

## 225轮：@put 标准 JSON 嵌套规则边界

- `PARSE-023`：完整JSON对象边界识别并在外层拆段时保护，参数内模板、@js/<js>、对象花括号、引号/反斜杠、替换符和组合符均保持原文，再在所属阶段执行值规则。直接接JS保留输入内容，备选按需取值，缓存命中重新读取内容；typed正则入口补执行声明并保留捕获上下文。
- JS字符串/注释/正则中的@put文本不作声明；无效/未闭合JSON内部程序不越界执行。真实HTTP搜索、发现和下载回归通过。修正核心夹具对3db509a修前9通过/40失败，修后含追加JS文本护栏及版本检查9文件217项通过，严格分析0问题。
- 保持partial：标准JSON边界是Windows修复，固定jingshiro@ae1c1622 AnalyzeRule.kt:445-475仅作为声明求值语义参考；宽松GSON、完整持久scope及所有混合语法未实现。本轮未做Android设备差分、外网真实源或真人Windows验收。隔离Release/正常pre-push全量/Git终态见WORK_LOG与`build/task-tmp/put-boundary-225-20261123/`。
- 下一批推进传统RSS jsLib、AnalyzeRule/source上下文和详情/分页消费；WebView DOM和其它平台桥继续由真实阻断样本驱动。

## 224轮：规则阶段类型与 JS 完成值

- `PARSE-015`：模板与whole@get阶段保留String；文本列表末端在替换后拆行，数组项内换行保留，下载列表继续统一URL收尾。`PARSE-016`：元素结果保持完整单项，阶段间JSON对象/数组与嵌套字段可消费；最终仍序列化，不保留原生Node/JXNode身份、方法或循环对象。
- `PARSE-009`：QuickJS负责程序完成值，修复嵌套回调/尾分号/注释导致空列表；先进行不执行用户语句的语法探针，再选择普通程序或显式return函数体。用户脚本只执行一次，空结果和运行期SyntaxError不触发重放；共享jsLib闭包计数和阶段局部变量隔离有回归。
- 最终核心夹具对2150b08解析器修前6通过/21失败，修后9文件184项通过；本机HTTP验证模板/变量/回调下载列表、搜索/发现对象列表。三个条目仍partial。严格分析/全量/隔离构建/Git以WORK_LOG及`build/task-tmp/rule-types-224-20261123/`为准，未进行Android设备差分、真实外网源或真人Windows验收。
- 新发现`PARSE-023`：@put值内的模板花括号和@js标记会被提前截断/分段，独立记录尚未修复。下一轮先修该明确缺陷，再接传统RSS jsLib/source上下文；WebView DOM继续由真实阻断样本驱动。

## 223轮：URL列表末端收尾与实际消费者

- `PARSE-020` 的Dart `getStringList(rule, isUrl: true)`与JS `java.getStringList(rule, true)`现在共用URL收尾：逐项按最终响应地址补全、过滤空白、保序去重；在规则链/替换/列表组合后执行，避免改变`%%`行槽或`||`选择。
- 文件下载列表接入统一入口；真实回环HTTP验证搜索/发现脚本、目录循环停止、正文第二页与空白终点、重定向下载列表。正文仍先校验原始候选形态，不把HTML编码成地址后绕过校验；自动化专项8文件137项通过。
- 状态仍为partial：Windows保留特殊scheme、URL选项和模板策略，空白项明确剔除；不宣称Java URL全等价或全部RSS/宿主入口已覆盖。完整门禁/隔离构建/Git见WORK_LOG及`build/task-tmp/url-list-223-20261123/`。
- 下一批优先`PARSE-015/016`模板/变量末端类型与对象节点；同时针对`PARSE-009`已复现的嵌套回调隐式返回问题建立正式回归。传统RSS jsLib/source上下文、WebView及Android设备/真人Windows验收继续单列。

## 222轮：规则解析与传统 RSS Cookie 收尾

- 整段JS逻辑运算不再被元素组合拆开；搜索/发现/目录保留每条正则捕获组，模板插值与replacement分离。
- 字符串/元素各列表入口统一首个非空分支长度的`%%`交错规则；补根索引、负step及正文单次实体解码回归。
- RSS Cookie开关从JSON/数据库贯通Provider和HTTP，禁用过滤登录态Cookie但保留显式头；最后一个空值Cookie可删除。完整Cookie协议与WebView未闭合。
- 本批八项均为partial；PARSE-012/018从missing推进为partial。专项302项通过，完整门禁/构建/Git结果见WORK_LOG及`build/task-tmp/rule-closeout-222-20261123/`。PARSE-020仍为下一独立批。

## 221轮：传统固定 RSS Cookie 消费链

- `RSS-009` 从“仅 JSON 缺省和字段保存”推进为传统固定 XML RSS HTTP 消费的限定实现：`enabledCookieJar` 通过 `RssProvider` → `RssService` → Dio 请求上下文传递；禁用时不自动注入共享 Cookie，也不保存响应 `Set-Cookie`，手动 `Cookie` 头仍优先。
- 普通 2xx 和 HTTP 错误响应的 `Set-Cookie` 都按最终响应 host 写入共享 `SourceCookieStore`；host 匹配保持精确或子域规则，不把一个 host 的 Cookie 串到其他 host。数据库 v18→v19 为旧 RSS 源添加默认 `true` 列，JSON 往返和旧行迁移均有回归。
- 这不覆盖 RSS `jsLib`/AnalyzeRule 规则上下文、WebView DOM、文章详情/分页规则、完整请求选项和 parser 方言；普通书源与订阅规则的其他入口不因本批变为全兼容。Android 设备差分、真实外网源和真人 Windows 验收仍未完成。

## 220轮：规则驱动订阅源 jsLib 与共享限流

- `RSS-008/010`、`BASE-006`、`ENV-001`均维持partial。订阅源 JSON/数据库保存 `jsLib` 与 `concurrentRate`；schema v17→v18为旧表幂等补列并保留旧记录。
- 规则驱动订阅源列表字段、分页规则和文章正文规则在 `SourceJsLibrary` 上下文中执行。真实回环HTTP确认列表解析可调用jsLib，详情正文可调用同一源的jsLib；列表和详情请求使用规范化订阅源 URL 作为同一限流 key，并以服务端到达时间断言间隔。
- 限流仅覆盖该规则驱动订阅入口。传统固定 XML `RssService` 尚未执行 jsLib，也没有接入同一 AnalyzeRule/source 规则上下文；传统 RSS 的 Cookie、WebView DOM、请求选项/parser方言仍未闭环。不要把订阅规则链的有限实现外推至全部RSS。
- 迁移、订阅解析和分页回归见 `test/dao/subscription_source_migration_test.dart`、`test/model/subscription_parser_test.dart`、`test/model/subscription_android_next_page_test.dart`；全量门禁及真人/平台验证结果见本轮 WORK_LOG。

## 218轮：RSS JSON 导入 Cookie 缺省

- 新导入的 JSON 订阅源缺少 `enabledCookieJar` 时，解析并写入 Companion 的值现为 `true`；显式 `false` 保留。手动创建订阅源默认和已保存数据库记录不变。
- 这只对齐新 JSON 导入缺省，不证明 RSS 的 HTTP/WebView Cookie 全链路兼容；WebView 同步仍受字段控制，而普通书源 HTTP Cookie 拦截器未按该字段隔离。`RSS-009` 保持 partial，`SRC-010` 不因本轮升级。

## 217轮：普通规则源状态与基类方法消费

- `BASE-021~025` 已在普通 `AnalyzeRule` 生产入口验证：整表 `source.getVariable()`、`setVariable`、单参数 `putVariable`，以及双参数写入和 `null` 删除；独立 `source.get/put` Map 支持跨规则实例读取，并复用 `SourceInfoMapStore` 的 CacheDao 持久化。
- 这五项仅代表普通规则桥的限定语义，不覆盖 RSS 消费、通用 source 自动初始化、`refreshJSLib`、动态并发率、WebView DOM 宿主或 Android/JVM 完整对象契约。其余源状态/登录字段和 parser/HTTP/WebView 缺口继续按底表排期。

## 216轮：动态登录表单首次生成与状态初始化

- `SRC-014/BASE-018/UIFMT-002~005`仍为partial。真实书源登录页异步消费`@js:`/`<js>`，调用loginUrl定义、jsLib和既有HTTP执行链；支持JSON数组字符串，原生JS数组为桌面扩展。顶层return保留当前词法作用域，不另建一套网络或JS桥。
- 静态/动态表单打开时补缺初值并持久化，保留显式空文本、空格及未知key；生成脚本put/remove后重新读缓存。表单保存或动作前合并最新缓存，修复旧快照冲掉新token或复活已删除隐藏key。初始化完成再建立控件，加载中退出不晚建controller；已开始的初始化/显式脚本状态写入可在关闭后完成，不宣称取消或事务回滚。
- 固定预期：归档jingshiro@ae1c1622 `BaseSource.kt:187-208`及`SourceLoginDialog.kt:102-130`；只复用设计。Windows策略是在登录页按缺失值补齐，保存值优先；通用source对象自动初始化、reUiView/upUiData、viewName/style、长按及平台桥仍未完成。沿用有界HTTP重放，不承诺任意脚本副作用一次或死循环可中止。
- 修前8项入口回归失败；HTTP夹具首次放在FakeAsync内绑定端口而挂起，已改runAsync，不把夹具失败算产品缺陷。修后8文件63项相关回归通过，回环HTTP生成只发一次及加载中关闭均有断言；完整门禁/版本/构建见`build/task-tmp/source-login-ui-js-20261121/`和WORK_LOG。560×480、125%文字、深色组件检查；原生Windows/外网/Android设备差分/真人GUI均未做。截图0。

## 215轮：静态书源登录表单与保存恢复

- `SRC-014/BASE-018/UIFMT-002~005` 更新静态表单实际消费证据，状态均为partial；chars/default从missing改partial。JSON导入经内存DAO进入真实登录页，default、toggle/select、选择action及登录runner获取当前Map已验证。
- 已保存文本优先，显式空文本和首尾空格保留；未知已有登录键不被可见表单删除。缺失chars禁用选项，去null/重复，旧保存选项仍可见；这是Windows安全降级，不伪造Android占位文本。窄窗560×480、125%文字、浅深主题布局及退出纯表单路径通过组件检查，无截图/原生真人结论。
- 动态JS loginUi、viewName/style、长按/动态UI回调、通用source对象自动初始化仍未实现；不会把登录页的getLoginInfoMap消费称为全链绑定。无外网登录、Android设备差分或真人GUI验收。
- 修前真实表单默认账号为空，旧选项控件缺失并发现未初始化WebView释放错误；修后真实Widget→缓存→QuickJS动作回归，完整门禁/隔离构建见工作日志及 `build/task-tmp/source-login-ui-20261121/`。

## 214轮：文件型书源下载与本地导入

- `RULE-043`从未实现改为部分实现：原JSON规则经DAO读回后，类型3详情按列表提取并补全下载链接，跳过目录；空列表明确失败，不以搜索结果伪装普通小说。链接为详情会话临时数据，不入库或备份JSON。
- 实际详情按钮经本机HTTP下载原字节，消费书源头/URL方法和选项；保存插件边界验证TXT/EPUB入本地书架、ZIP仅保存、取消保存不入架。提供Data URL、响应文件名和type补后缀；离开页面取消请求，单文件128 MiB上限。
- `SRC-027/SRC-004`仍为部分实现：未做Android设备差分、外网源或真人Windows保存对话框；WebView下载、压缩包解压、其它格式内置阅读和大文件流式保存未实现。其它源状态/登录字段、剩余parser方言与必要WebView宿主仍按底表拆分。
- 证据：本节三行及`build/task-tmp/source-download-urls-20261121/`。基线详情服务的行为红测实际type=0/预期136；修复后生产链回归，最终门禁及构建单独记录。

## 213轮：详情书名与作者覆写门禁

- `RULE-042`现有回归证据：`BookInfoRule.canReName` 作为非空门禁，允许有效详情书名/作者更新已有搜索结果或书架身份；缺省、空串或空白时保留已有身份；原身份缺失时仍由详情补齐。无效详情值不覆盖有效旧值，调用方也可显式关闭覆写。
- 字段经书源JSON导入、内存Drift DAO读回、详情生产请求、书架详情刷新和编辑表单验证。刷新把已有书名/作者作为种子传回，门禁打开才会更新身份；规则字符串不作为额外变量存储。
- `SRC-027`继续为部分实现：`init` 与本轮 `canReName` 已闭合；`RULE-043 downloadUrls` 文件型源下载链尚未接通。未做Android设备差分、真人GUI或真实外网源验收。证据及门禁结果见 `build/task-tmp/source-state-rename-20261121/`。

## 212轮：书籍详情规则初始化

- `SRC-027`仍为partial：已闭合详情初始化字段的JSON导入→内存DAO读回→`BookInfoService`真实消费者；当时 `canReName` 与 `downloadUrls` 未完成，后者仍待实现。
- `RULE-032`为partial：测试证明非空CSS `init` 选取详情内容后，书名、作者和目录相对地址规则从选中节点解析；空白/缺省规则保持原内容。详情规则表单也可编辑`init`。
- 证据先红后绿，覆盖单次请求、源/书籍身份、变量未误写及相对链接基址。未单独验证XPath、JSONPath、JS语法，不外推为所有初始化规则已兼容；无Android设备差分/真人GUI验收。相关测试与实现见`test/model/book_info_init_rule_test.dart`、`test/ui/source/rule_form_editor_test.dart`，全量/分析/隔离构建终态见`build/task-tmp/source-state-20261121/`。

## 211轮：普通搜索/发现主请求消费URL选项

- `URL-001/004/007/022/027` 的普通搜索和发现入口现实际消费 HEAD、POST正文、非null `type`（含空串）及独立代理；请求/响应字节由回环 HTTP 观测，不再只验证 URL parser 输出。代理优先级、`direct`、重试保留、代理元数据不发送为HTTP头均有断言。
- POST 复用既有请求准备语义：默认表单执行编码并避免二次编码，尊重 URL 声明字符集，不误用书源响应回退字符集；JSON 和 XML 保持原文并推断 MIME，显式非空 Content-Type 保留原始正文。固定 Android JSON fallback 与 Windows XML MIME 是已记录的平台策略差异，不宣称逐字节一致。
- 顺带修复分页选择器对请求选项正文的误处理：页码选择只作用于 URL，XML 正文标签与正文模板保留；页码 URL、XML 字符串和既有选项 JSON 均有 parser/业务链回归。未扩成宽泛格式重写。
- 专项覆盖普通搜索和发现两条实际生产入口，经本机 HTTP/代理端点测试；合并旧解析器、AnalyzeUrl、发现链与请求链共 **80 项行为回归 + 1 项版本一致性检查通过**。这是 Windows 回环验证，不是 Android 设备差分、真人桌面验收或真实书源网络验收。完整全量、最终 `lib` 严格分析、隔离 Release 与 Git 推送仍以本轮任务终态记录为准。
- **仍待处理**：RSS 不消费上述完整 URL 选项；POST+WebView、XML 响应头处理、URL/字段和库初始化 HTTP、源状态/登录字段、剩余 parser 方言与 WebView 宿主仍未闭合；代理/请求对象也没有因此成为全平台等价。后续按既定批次继续，不在本批自动开始。

## 210轮：既有脚本请求入口的真实响应

- 四个实际消费者（AnalyzeUrl `bodyJs`、WebBook搜索/发现 `bodyJs`、登录脚本）共享缓冲响应及有界异步重放。`ajax`仍为正文字符串；`connect`和`ajaxAll`提供有限StrResponse读面，`get/head/post`提供有限Jsoup响应读面，读取真实状态码、头、Cookie与地址，不构造成功200。
- 固定Android源码区分两类策略：`connect/ajax`使用URL规则并跟随跳转；`get/head/post`接受显式URL/头/原始POST正文，不继承source.header、不自动跳转，HTTP错误可catch。相对URL保留Windows扩展。`callTime()`为实际耗时数值，正数callTimeout取消网络；0/完整重载、返回Java对象图与`StrResponse.toString()`语义仍不等价。
- 首次cache miss用pending中断依赖，不再用空字符串提前提交POST；批量最多64项、默认最多4并发且结果保序。AnalyzeUrl父限流slot内串行借用，不重入死锁。网络失败缓存null、默认最多6轮取数；重放不保证任意JS/本地状态副作用只执行一次，显式登录状态写入沿用既有非事务行为。不是同步HTTP或原生JS硬执行预算。
- 真实QuickJS+回环HTTP生产入口先有20项红测；修复后专项及审查追加覆盖见`build/task-tmp/source-response-20261121/`。底表30项仅更新有限证据，其中14项由missing改partial，无条目据此升为verified；无Android设备差分、原生GUI或真人验收，不同步日常206包。
- **当时下一子组（211轮已完成限定义务）**：普通搜索/发现主请求的HEAD、binary type、独立proxy、XML MIME及无Content-Type表单编码（`URL-001/004/007/022/027`）。具体消费者失败和修复后的回环断言见211轮；本轮`URL-039`正文脚本共同根因已处理，不能再概括为全部bodyJs缺失。其余源状态/登录字段、parser方言及必要WebView宿主仍排在后续。

## 209轮：普通HTTP最终地址与规则双基址

- `URL-030`、`PARSE-002/019`只更新本批证据，仍为partial。真实回环HTTP修复前7项均失败；最终25项专项（含版本）通过，含真实QuickJS、内存DAO、六入口登录检查、POST次数和数组分页，不是Android设备差分或原生GUI验收。
- `AnalyzeUrl.responseUrl`保留原请求身份；Dio相对Location逐跳按前页解析，不直接把可能仅有路径的`realUri`当完整地址。失败/非HTTP清旧值、binary早返、`requestResponse`及最终响应Cookie均有断言；不新增探测请求或改变限流。
- 搜索/发现使用最终列表页；详情/目录/正文/漫画保留脚本原base与链接redirect双基址，桥内`java.getString(...,true)`继承最终地址。各分页独立传递，不同别名指向已解析最终页时不重复追加，源身份/书籍入口/缓存键不变。
- WebView最终导航地址、RSS请求链、旧原始HTML缓存重解析及空URL回退未交付；完整JS Response、库初始化HTTP与原生执行预算也未由本轮结果外推。证据`build/task-tmp/source-http-20261121/`，最终全量/推送另见该目录终态。

## 208轮：BookSource共享库落地，桌面体验优先

- `ENV-001`～`ENV-005`、`SRC-009`、`BASE-006/029`按本批真实入口更新，仍为partial。内嵌脚本及JSON对象中的远程库按声明顺序执行，原生realm保留var/function/let/const/闭包，跨字段复用；不采用每次prepend库的伪支持。
- Windows有意按sourceKey+revision隔离，不让相同库的不同书源共享可变状态。准备结果通过异步服务边界传递，同步parser不下载；16项/16MiB文本缓存、4个空闲realm和下载并发/字节上限，均非整个JS堆的内存上限。不永久保存网络库、不预热全部源；动态发现点击后准备并提供加载/失败反馈。
- 生产入口含动态发现分类、URL/header/bodyJs及HTTP响应loginCheck、搜索→详情→目录→正文、付费动作、封面及漫画图片解码、loginUi脚本。WebView DOM登录校验仍待批5宿主桥接入，不由本批结果外推。DAO统一处理编辑/替换/部分更新/批量导入/删除失效；不相关变量和启停写不清热库。原JSON对象库的编辑/新建保存另有Widget→Provider→内存DAO回归。
- 本批只落地BookSource：RSS实际schema仍无jsLib字段，未顺带迁移；`source.refreshJSLib`及完整`source.evalJS`接口仍未实现。远程库正文目前UTF-8/BOM，下载不继承书源认证，库顶层HTTP明确拒绝；helper内请求继续使用既有规则重放，不等于同步HTTP全支持。无fetch/timer/Promise宿主保证。
- Windows `flutter_js 0.8.7`配套DLL实测忽略timeout参数，也缺memoryLimit/interrupt导出；受监督死循环探针18.42秒由外部终止。不能宣称脚本CPU/内存有硬上限或恶意脚本不会阻塞UI。兼容bridge执行预算需独立验证，不能以Dart Timer/Isolate.kill冒充原生中断。
- 实际QuickJS、回环HTTP生产链、内存DAO和Widget专项见`build/task-tmp/jslib-20261121/`；无新增截图/Android设备差分/原生GUI验收。小型发现链路交替采样各5次，无库/有库中位499.470/502.510ms，稳态有库500.517ms，受既有500ms主机限流主导，不能据此推定精确库开销或所有书源性能。最终全量/推送终态见该目录`push-result.json`。

## 207轮能力盘点与实际补缺（历史）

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
- **执行环境**：208已接BookSource共享库，RSS/库初始化HTTP/完整source方法、原生执行预算等仍未完成，详见上节；订阅WebView的导入/导航桥不等于Android的java/source/cache/Promise宿主桥。完整继承对象接口、平台/JVM反射边界及两参考差异逐行保留，不因静态声明数量推定使用频率。
- **网络阶段**：209普通HTTP六入口最终地址及210上述四个消费者的有限响应读面已接；RSS/WebView、旧原始HTML缓存、URL模板/AnalyzeRule字段HTTP、库初始化HTTP及完整source方法仍未闭合。完整Response/重载/批量skipRateLimit仍缺；搜索/发现主请求HEAD、type、proxy、MIME及表单消费交下一子组，POST+WebView另需验证。`bodyJs`共享有界重放，不等同同步执行；随机URL、时间戳、持续本地副作用及原生执行预算仍有限制。
- **工具API**：编解码/加密桥只覆盖 `JsRuntime`入口，WebView自建java对象不在覆盖内。AES仅CBC/ECB及PKCS5/7/NoPadding、16/24/32字节key；null随机key、缺IV、其他模式/算法显式拒绝。RSA/DES/签名、字体/文件/平台API等不在本次实现范围。字符集依赖现有codec，不能将GBK别名当作完整GB18030支持。
- **平台/检测**：WebView2原生资源拦截与按源代理仍有历史限制；扫描器静态状态没有据此批量改成“支持”。缺乏失败样例或本机无法等价运行的项保留未验证，不伪造通过。

## 后续开发排期（2026-11-21，207之后）

**范围澄清**：底表同时记录①解析语法（CSS/XPath/JSONPath/正则/阶段传值），②执行现有书源规则必需的请求/响应、脚本与源状态依赖，③Android平台扩展/JVM开放接口。后两类不是新增的解析语法；盘点到也不等于全部纳入开发。当前目标仅为桌面阅读所需的规则兼容，平台扩展须有实际规则阻断证据、桌面收益及风险评估才立项，不能按声明数量机械复刻。

原排期以已推送的 `8ca6394a / 1.0.111+207` 为起点，继续使用当前隔离工作树；208已交批1的BookSource可独立验收部分，其余按下表依赖继续。桌面体验、响应和资源占用优先，兼容可观察规则行为，不机械复刻Android内部架构；按阻断范围、依赖关系和真实书源收益排序。1640条含重载、继承及返回对象声明，不能把missing条目当成同等数量的独立功能机械移植，也不据此承诺完成日期。

| 批次 | 能力范围与前置依赖 | 真实入口与完成条件 |
| --- | --- | --- |
| **1．jsLib与统一执行上下文（208部分落地）** | `ENV-001`～`ENV-005`、`SRC-009`、`BASE-006/029`的BookSource部分已接；`RSS-008`已补传统RssSource字段与v17迁移，226接通传统Feed请求头共享库；XML字段/详情/分页规则仍未接；完整宿主仍有缺口。精确实现/限制见JSON的`implementationPlans.jsLib.currentDelivery`。 | 已验var/function/let/const/闭包、按源隔离、调用bindings恢复、初始化一次、有序远程依赖、编辑下载竞态及失败重试与生产链。RSS字段持久化及传统请求头上下文有回归；227已补规则驱动订阅请求前库；传统XML字段AnalyzeRule仍待。库HTTP/状态依赖交批2/3闭合。Windows原生执行预算须单独补，不得声称当前DLL已能硬超时。 |
| **2．统一请求与真实响应契约（209地址、210响应、211主请求子组部分落地）** | `URL-030`、`PARSE-002/019`已接普通HTTP最终地址；210补四个既有消费者响应/有界重放；211已实测搜索/发现的`URL-001/004/007/022/027`。其余边界按生产失败样本闭合；不机械移植完整对象图。 | 已测实际状态/头/地址、HEAD、原始POST、跳转策略、批量顺序与并发、错误/正数取消，以及搜索/发现方法、type、MIME/表单、代理与重试。RSS/WebView、字段/URL模板HTTP、XML响应处理、完整重载和库初始化HTTP仍有限制。 |
| **3．源状态、登录与字段消费闭环** | 依赖批1/2；`BASE-*`、`SRC-*`、`RSS-*`中的变量、args、Cookie/cache、loginCheckJs、刷新/重取，`RULE-*`中的BookInfo.init/canReName/downloadUrls，以及`UIFMT-001`～`UIFMT-021`规则驱动的发现/登录表单与动作。 | 原JSON导入→隔离DB/DAO读回→真实业务消费者，逐项断言缺省/显式空值/类型、写回、跨源隔离、重启恢复、缓存期限、动态控件动作、登录前后响应及失败重试。已有store和导入链优先复用；不另建一套状态桥，不以字段可保存或返回成功当功能已实现；完成批1/2依赖回验。 |
| **4．解析语法、方言与阶段结果收尾** | 固定预期/失败夹具可从批1并行准备；共享主链整合以批1～3契约为准。优先`PARSE-003/004/005/008/011/012/018/019/020`及剩余模板/变量上下文，再按失败样本补CSS/JSoup、XPath、JSONPath、Java正则差异。 | 测列表提取→逐项字段→后续JS→替换→URL完整链，包含显式模式优先级、正则捕获组、HTML解码、空/列表URL、JSON union/null/filter、CSS上下文及XPath混合结果。去读书发现固定回归持续保留，不扩展到该源手机端也失败的详情/目录，不无证据删除Windows已有扩展。 |
| **5．Windows WebView/DOM与宿主桥** | 依赖批1～3，DOM规则复用批4；`PARSE-010`及`JS-*`的webView/startBrowser等入口、登录和RSS桥。区分QuickJS同步宿主与WebView异步Promise语义。 | 真WebView2验证`@webjs:`、java/source/cache、POST/headers、RSS列表/详情、登录与一键书源导入的实际点击/回调；取消、超时、失败、来源隔离均有明确结果。原生资源拦截、按源代理等限制单列，不能把能展示网页或已有导入桥当完整规则支持。 |
| **6．扩展API分组补齐与综合收敛** | `JS-*`剩余编解码/加解密、图片解码`ENV-006/007`、字体、文件/压缩包、`UIFMT-022`规则补全及其余平台替代逐组实施；已证明阻断常用源的签名等能力可提前插入相应批次，不必等最后。 | 核对精确字节、编码、参数/重载、返回类型和实际入口；保留已有codec/AES回归。代表性源串联导入→发现/搜索→详情→目录→正文及图片/登录/RSS，逐项补wired/unverified证据；按已验证范围校准现有兼容扫描器及不支持诊断。任意JVM类、反射、Builder/流的开放对象图单列可行替代与限制，不能假称全等。 |

未在表中逐一列号的条目按底表所属契约分配：`ENV-008`～`ENV-010`随批4后端，`ENV-011/012`随批5/6宿主与工具；`FORK-001/002/003`分别在批3/3/2评估两参考差异和Windows适用性，不能静默合并互相不同的规则。十个ID族均有归属；各批开工须列精确ID子集，不能让低频或未验证项从待办中消失。

### 批次执行与交付约束

1. **每批先圈定ID与断言，再编码**：沿用固定Android版本，选原始规则和固定响应，记录实际消费者及修复前失败。无Android执行条件时使用固定源码/依赖探针预期，并明确不是双端实测；有条件再做相同输入的Android差分。
2. **不等最后才验证业务**：每个可交付子组都需生产链回归；大批次按可独立验收的能力拆小提交。专项通过后由正常pre-push承接一次终态严格分析与全量，并构建隔离正常入口Release。产品修改按规范递增版本、更新底表/变更/日志、提交推送；真人验收与自动化通过分开记录，未经授权不自动同步日常包。
3. **并行研究、串行集成**：可并行做Android预期探针、HTTP回环夹具、parser失败样本和RSS导入测试；`JsRuntime/AnalyzeRule/AnalyzeUrl/LegadoUrlParser`及生产source映射由同一集成人串行修改。独立后端文件只有明确独占范围才能并行写；上下文、重放和变量写回共用契约。
4. **优先级可由证据调整**：新复现且修复面小的parser等阻断可提前处理；没有新证据不反复重盘全表。发现需新增复杂架构/依赖或扩大产品范围时，先给可运行证明、影响和选择；作用域门禁失败不得降级为伪兼容后继续扩散。
5. **覆盖按行为、不是按声明数结算**：每次只更新受影响能力；`verified`限列明入口/断言，其余partial/missing/platform/unverified保留原因与下一动作。后续新缺陷必须补入能力表和生产链回归，不能只修单个书源后结束，也不承诺任意Java宿主程序在Windows完全等价。
6. **范围与空间保护不变**：规则驱动控件只补必要消费，不重做主题或无关UI，不顺带改EPUB或阅读配置；不动主区已有成果、BAT/dist/日常Release及真实用户数据。复用隔离工作树和现有夹具，保留关键日志，开工/交付运行空间检查，活动项目保持5GB以内。

## 各模块实现位置与注意事项

| 模块 | 源项目能力 | 实现说明与注意事项 |
| --- | --- | --- |
| URL 解析 | `{{}}` 模板、`<js>`、`@js:`、分页选择器、URL option JSON | 已统一到 `LegadoUrlParser`。遇到新 option 时补测试 |
| 响应处理 | `bodyJs` | AnalyzeUrl与WebBook复用共享有界重放；父限流slot内串行，失败保留原正文；限制见210及上节 |
| JS HTTP | `java.ajax/get/head/post/connect/ajaxAll` | 210上述四消费者接有限真实响应读面；字段/URL模板等其他入口不外推，不能当作完整Android Response接口 |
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

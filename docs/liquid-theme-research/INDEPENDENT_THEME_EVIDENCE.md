# 独立 Liquid 主题：页面清单与核查证据

本文件供[外部审核材料](INDEPENDENT_THEME_EXTERNAL_REVIEW.md)及[原规划](INDEPENDENT_THEME_PLAN.md)追溯证据。2026-11-11核查HEAD为`2b7a6be4`，产品实现仍为`33bef799`／`1.0.92+188`；视觉比较基准为`3d84ec0c`。以下是源码事实、已有测试及明确标注的建议，不是本轮产品实施或GUI验收。第7–11节为本轮补充；第9节根据“未经同意不自动采用Liquid”的要求修订原迁移推荐。用户已初步认可第一阶段，本轮保留其效果。

## 1. 第一阶段实际改了什么

|位置|核查结果|
|---|---|
|[AppTheme](../../lib/ui/theme/app_theme.dart)，7、79、107、132、503行|枚举仍只有quietLibrary、precisionLibrary、modernEditorial。默认仍为quietLibrary；中文由“安静书房”变“静水书房”。该分支替换为B颜色和组件主题，其他分支仍由种子生成。没有独立Liquid类型。|
|同文件，93行|缓存键为(profile, brightness)，支持既有外观与明暗分离，但尚无original/liquid维度。|
|同文件，136行起|B浅／深画布F1F0ED／141319、表面FCFBF9／211F28、交互2457D4／9BB6FF；导航、文本、卡片、输入、按钮、开关、复选／单选、标签、弹窗、菜单、滚动条和提示统一。未单独配置Tab、下拉菜单、SnackBar、进度指示及分段按钮的完整视觉规则。继承默认不等于未受影响，也不等于已完成设计。|
|[布局常量](../../lib/config/app_constants.dart)，49、62行|只增加标题20及控件圆角6；原布局令牌、导航960／1180断点、网格公式未改。|
|[主窗](../../lib/main.dart)，498、697行|MaterialApp明暗改读isAppDarkMode；书架搜索外边距改读pagePadding。后者没有按B分支限定。|
|[书架](../../lib/ui/bookshelf/bookshelf_page.dart)，248、509行；[卡片表面](../../lib/ui/bookshelf/book_card_surface.dart)，28行|网格增加悬停／焦点／多选表现和完整书名提示；列表增加边线。所有旧外观都会使用这段组件，而非仅quietLibrary。不能只恢复旧seed就称原界面完整恢复。|
|[阅读页](../../lib/ui/reader/read_page.dart)，3214、3321、3684、4404行|上下工具栏改读Theme，菜单改称正文日间／夜间模式。改动适用于全部外观；正文Painter、分页及翻页算法未修改。|
|[配置Provider](../../lib/providers/read_config_provider.dart)，120、206、276行；[设置](../../lib/ui/settings/settings_page.dart)，68行|新增app_dark_mode，旧night_mode留给正文。保存仍在同一_save中写外观及阅读配置；新增外观类型可沿用Provider，无需另造状态体系。|

第一阶段对同一主MaterialApp下的标准组件有全局影响，因此“未逐页改造”应写成“继承通用主题、局部未完成”，不能写成完全未接入。

设计依据是既有 [VISUAL_SPEC](phase2-b/VISUAL_SPEC.md)、[图册](phase2-b/GALLERY.html)和[原型](phase2-b/prototype/index.html)。这些旧设计材料描述的“全局夜间联动”已被188及本轮明确边界取代；图册仍是参考，不是新增页面已实施证据。

## 2. 推荐的数据模型与最小改造面

推荐三项独立状态：主题体系original／liquid、旧外观profile、外壳明暗bool。保留app_visual_profile原值作为原主题的外观偏好；Liquid使用已批准的B布局与颜色，不把“紧凑工具”和“编辑排版”悄悄删除或强行套成Liquid变体。切回原主题恢复其旧profile；切体系保持外壳明暗。正文night_mode及ReadConfig仍是第四个独立领域。

原主题默认分支采用3d84ec0c的Colors.blue种子、原ThemeData和原布局值；另外两个旧profile保留。当前B实现提取到Liquid分支，不能撤销用户认可的成果。若要求像素级恢复旧书架，需要把边框、悬停、搜索间距等页面差异也表达为主题令牌；保留同一Widget树、回调及控制器，避免为主题切换更换页面Key或创建两套业务树。正文隔离按现行原则保留，不恢复旧全局夜间联动。

|阶段A最小模块|拟议变更与边界|
|---|---|
|app_theme.dart|增加体系分派；缓存包含体系、适用profile和brightness；B及原主题都输出相同类型的语义令牌，保证ThemeExtension可插值。|
|read_config_provider.dart|增加稳定字符串键，如app_theme_type；保留旧profile/night/app_dark；外观保存只写外观字段，避免未加载时落盘默认正文配置。处理非法值、写失败及重入。无需数据库迁移。|
|main.dart|向主题工厂传体系；首个主界面构建前完成外观读取，或用已就绪外观快照门控；资料库切换等待／失败界面复用同一快照。只给外观加准备步骤，不移动全部数据库Provider。|
|settings_page.dart|现“应用外观”扩展为体系选择；原主题显示既有profile，Liquid显示静水书房。明暗单独切换并保存，正文主题入口保持独立。|
|backup_service.dart|把体系、迁移标记和app_dark_mode加入精确白名单；兼顾collect、restore及用户主动clear的一致性。迁移本身绝不能调用clear。|
|bookshelf_page.dart、book_card_surface.dart|通过样式令牌区分原／Liquid，保留一套卡片及业务回调；封面区域、0.7整卡比、列数、选择及滚动不变。|
|main.dart搜索间距、read_page.dart工具栏|明确原／Liquid各自展示值，避免共用页面层样式继续污染原主题；不改正文计算。|

合计核心8个现有产品文件；AppConstants已有新增常量可保留，不必回滚。是否拆出一个小型主题令牌文件属于组织选择，不需要引入依赖。相关测试随阶段A新增，当前尚未执行。

## 3. 持久化与升级矩阵

本节为`2b7a6be4`时的候选方案记录；其中“模糊记录暂保B、进入外观设置再确认”不能满足所有旧版本无静默视觉变化的要求。本轮比较及推荐以第9节为准，尚未实施。

|输入记录|建议处理|
|---|---|
|已存在合法app_theme_type|按显式选择恢复；app_dark_mode单独恢复，不随体系切换重置。|
|无新键，profile为precisionLibrary或modernEditorial|归原体系，完整保留profile和明暗；不写成Liquid。|
|无新键，profile为quietLibrary或缺省|无法精确判定187旧默认和188当前B：两版同名，188加载不写app_dark_mode，仅保存时才有该键。存在此键是线索，缺失不是版本证据。|
|上述模糊记录|推荐兼容预览保持当前B；首次打开外观选择时说明旧／Liquid差异，用户确认后写新类型。用户若要求所有直升旧版默认原样，则必须接受一次明确选择，不能声称可无感推断。此迁移取舍待审核。|
|全新安装|默认原主题或Liquid是产品决策；现无安装身份标记，彻底空偏好也可能来自旧版或旧备份，不能当作可靠版本证据。|
|未知类型／未知旧profile|可用已知兼容外观兜底，但保留未知原值，不能一加载就覆盖；待用户显式选择。|
|新格式备份|保存并恢复体系、profile、明暗与确认标记；同一套验证用于公共／私密会话，因为这些偏好不是数据库隔离字段。|
|旧备份无新键|保留目标端已有类型和外壳明暗；若目标端从未有外壳键，按night_mode只读回退。恢复旧profile不应悄悄改变已确认体系；原有数据库恢复策略不扩大修改。|

确认选择时写类型及外壳明暗，迁移标记最后写；加载可恢复部分写入，不把一次失败当成迁移完成。设置页应有持久化失败反馈。不要依靠版本号、文件时间或用户书库内容推断主题选择。

明确缺陷：[backup_service.dart](../../lib/model/backup_service.dart) 58–73行的白名单包含config_、tts_、app_visual_profile、night_mode、use_global_config，**不含app_dark_mode**；123、250行使备份和恢复都忽略此键。新安装恢复现有备份时可能重新跟随正文夜间；已有目标端则留下旧外壳值。现测试未覆盖这个键。本轮只记录，不修复。

启动风险：[main.dart](../../lib/main.dart) 460行`ReadConfigProvider()..load()`在构建期创建，默认浅色及quietLibrary先存在，异步读取后才通知；420行资料库切换应用没有AppTheme。这是源码可见的闪变风险，本轮没有测量首帧或复现实机闪烁。

## 4. 全页面覆盖清单

状态：**已**＝第一阶段重点改造；**继承**＝主Theme默认控件已受影响，但未逐页达到B规范；**部分**＝两者混合；**独立**＝Flutter主主题不能直接接管的内容。硬编码列是人工核查的例子，不以搜索数量代表缺陷数量。风险指未来改造时须保护的业务行为。

|页面／入口及代码|状态；局部样式|后续范围|业务风险|
|---|---|---|---|
|主窗、左／底导航：[main.dart](../../lib/main.dart) 543|已；抽屉选中仍StadiumBorder，导入错误红色|体系分派、抽屉一致性、状态反馈|中：IndexedStack缓存、主菜单、960／1180断点；不重建导航|
|资料库切换等待／错误：同文件414|独立默认MaterialApp|传递就绪外观快照|高：不得触动库切换、重试和进度保护|
|书架网格／列表：[bookshelf_page.dart](../../lib/ui/bookshelf/bookshelf_page.dart) 113、248、509|已；删除／失败仍红色，书名13／作者11／状态10为密度约定|主题分支及动作语义|中：搜索、排序、列数、右键底部面板、多选；已有跨断点退出多选另记，不借机改行为|
|分组管理：[group_management_page.dart](../../lib/ui/bookshelf/group_management_page.dart) 138|继承；固定浅灰栏、蓝选中、透明hover|两栏列表与拖动反馈|高：重排、分组归属、删除条件|
|批量换源：[batch_source_change_page.dart](../../lib/ui/bookshelf/batch_source_change_page.dart) 110|继承；蓝提示、灰操作区|进度／失败／停止状态|高：批量任务和取消，不能切主题重启任务|
|Web服务导入：[web_service_import_page.dart](../../lib/ui/bookshelf/web_service_import_page.dart) 207、279、510|继承；错误红、按钮加载白色|预览、源选择、导入进度与菜单|高：导入快照、勾选、写库及密码字段|
|书籍详情：[book_info_page.dart](../../lib/ui/book_info/book_info_page.dart) 588、891|部分；头图固定白字、遮罩；阅读按钮仍通用蓝|保留300／紧凑252头部，补readingAction及收起后对比|中：来源条件、目录加载、换源、书名／作者搜索|
|独立目录：[chapter_list_page.dart](../../lib/ui/book_info/chapter_list_page.dart) 334、385|继承；浅底卷标题、黑字、VIP／付费固定色|目录、缓存／付费标签|高：固定行高、倒序、当前章定位和返回章索引|
|发现首页／搜索历史：[search_page.dart](../../lib/ui/search/search_page.dart) 219|继承；24圆角输入、灰蓝头像和分类|搜索／历史标签、展开分类、空错态|中：输入焦点、历史删除、展开源状态|
|独立在线搜索：同文件15|继承；复用SearchPage，自建SearchProvider|同一套样式，保留返回和Provider作用域|高：不能因换主题重建搜索、串入主搜索结果|
|发现分类结果：[explore_page.dart](../../lib/ui/search/explore_page.dart) 300、365|继承；固定灰蓝文字与占位，列表／大封面两布局|统一各布局、更多加载／失败反馈|高：itemBuilder加载更多、分页、来源解码，不新增请求|
|搜索结果：[search_result_page.dart](../../lib/ui/search/search_result_page.dart) 82、235|继承；灰顶栏、蓝来源徽标|列表、来源聚合标签与元信息|中：结果聚合、加载更多、详情参数|
|阅读上下工具栏：[read_page.dart](../../lib/ui/reader/read_page.dart) 3214、3321|已；阴影固定黑8%，位置原样|体系令牌，保留当前B|高：正文分页、进度与菜单收放不变|
|目录侧栏：[reader_drawer.dart](../../lib/ui/reader/reader_drawer.dart) 352、521|未完成，仅个别默认控件继承；白底、黑字、蓝选中|实色栏、当前项、Tab及焦点|高：保持56行高、420宽上限、卷项及滚动定位|
|书签侧栏：同文件624|继承；灰字、琥珀书签|复用目录行与图标语义|高：书签身份、删除及跳转|
|书内搜索侧栏：同文件667、832|继承；输入边线、命中块固定蓝灰红|搜索、停止、命中／当前项|高：72行高、搜索会话及定位，高亮不机械替换|
|阅读设置面板：[read_page.dart](../../lib/ui/reader/read_page.dart) 5203、5573、6255|继承；白分区、F7F9FC底、蓝选项|只换面板／控件外壳；色样和纸张预览保留实际ReadConfig颜色|高：实时预览、保存、单书／全局、图片与排版来源|
|选区工具条：[read_view.dart](../../lib/ui/reader/read_view.dart) 1215|固定灰800／白字|仅工具条表面、按钮状态|高：选区坐标、复制、书内／网络搜索、跳转规则编辑；Painter不改|
|阅读搜索条／定位Overlay：[read_page.dart](../../lib/ui/reader/read_page.dart) 5006、5133|固定黑白、橙色|统一浮层语义，读取浮层自身主题context|高：Overlay移除、计时、事件穿透，不重启搜索|
|阅读加载／空错态、左侧入口：同文件2851、3473|固定灰、半透明黑白|外围提示按所在纸面评估对比；正文内容区不强行换底|中：加载遮罩与点击阻挡|
|单书章节规则：[book_toc_rule_page.dart](../../lib/ui/reader/book_toc_rule_page.dart) 100|继承；灰提示、绿当前项|密集规则行／选择|高：章节重新识别及当前规则作用域|
|漫画阅读：[manga_reader_page.dart](../../lib/ui/reader/manga_reader_page.dart) 1007、1043、1245|独立黑画布；外围黑白、局部SliderTheme／ScrollbarTheme|画布保留；工具栏、目录／设置、缩放控件另行适配|高：缩放、翻页、位置与图片预加载|
|视频页：[video_player_page.dart](../../lib/ui/reader/video_player_page.dart) 377、522|独立播放器黑底；选集蓝浅底和局部滚动条|播放器画面保留；应用工具栏、选集面板主题化|高：播放会话、全屏、外部组件焦点|
|书源管理：[book_source_page.dart](../../lib/ui/source/book_source_page.dart) 221|继承；启用绿头像、白字、灰分组|列表、状态、搜索与批量栏|高：多选、启用、删除和导入操作|
|书源详情／编辑：[book_source_edit_page.dart](../../lib/ui/source/book_source_edit_page.dart) 240、1109|没有单独详情页；点书源进入编辑。保存硬编码蓝700、白字，诊断固定状态色|五Tab、基础字段和诊断弹层|高：未保存表单、校验、JSON及异步测试|
|规则表单：[rule_form_editor.dart](../../lib/ui/source/rule_form_editor.dart) 161|继承；已读Theme错误色，无Colors常量；局部字号／尺寸|统一输入／调试按钮，保留等宽和字段密度|高：JSON切换、未知字段、编辑控制器|
|书源登录：[book_source_login_page.dart](../../lib/ui/source/book_source_login_page.dart) 230、336、455、804|继承；灰URL栏、橙绿提示；动态loginUi表单；WebView独立|仅宿主工具栏、原生表单、Cookie弹窗|高：登录上下文、Cookie、网页导航；不注入强制CSS|
|书源URL迁移：[book_source_migration_page.dart](../../lib/ui/source/book_source_migration_page.dart) 8、60|源码存在但lib内没有外部构造／导入入口；固定蓝提示等|登记为未接入入口的页面，若保留可套样式；不擅自新增入口|高：实际功能会更新关联URL及缓存，本阶段不运行|
|书源规则订阅：[rule_sub_page.dart](../../lib/ui/source/rule_sub_page.dart) 61、90|继承；绿启用、灰禁用与时间|密集列表与添加／删除弹窗|中：订阅导入、刷新和启用|
|订阅管理：[subscription_page.dart](../../lib/ui/subscription/subscription_page.dart) 99、152|继承；蓝灰状态、12圆角、红删除|来源卡片、空态、菜单|中：当前源、刷新与清空条件|
|订阅源新增／编辑：[subscription_source_form.dart](../../lib/ui/subscription/subscription_source_form.dart) 149|继承；灰分隔、蓝Tab、灰字段标签|对话框／Tab／表单|高：控制器、规则字段与保存|
|JSON导入订阅：[add_subscription_dialog.dart](../../lib/ui/subscription/add_subscription_dialog.dart) 40、93|继承；绿预览、灰边线|解析状态、预览和选择|中：解析结果与导入勾选|
|订阅文章列表／网页模式：[article_list_page.dart](../../lib/ui/subscription/article_list_page.dart) 652、1049、1405|继承；灰分类条、蓝选中、固定12圆角；列表／头图／网格；WebView独立|列表各布局、已读／收藏、URL栏|高：不同模式、加载更多、滚动和登录回调|
|订阅文章内容：同文件1498|动态私有路由；Scaffold继承，内容HTML未关联AppTheme|宿主外壳；作者／源CSS保留，内容配色策略另审|高：WebView重建会重载内容；不得用换主题触发contentLoader|
|RSS阅读：[rss_page.dart](../../lib/ui/rss/rss_page.dart) 75、195、504|同页在源列表／文章列表切换；灰蓝硬色；文章用外部浏览器打开|两个列表与已读操作／添加／清空确认|中：PopScope返回、已读记录；外部浏览器不是Flutter页面|
|设置及应用外观：[settings_page.dart](../../lib/ui/settings/settings_page.dart) 40、636|部分；明暗已独立，外观仍三选一；分区标题灰，预览固定seed|增加体系选择，统一说明／预览及错误提示|高：持久化、异步保存和资料库恢复|
|正文主题／字体／背景等设置弹窗：同文件709、856、1031|继承；选中蓝50、灰轮廓；纸色为真实预设|外围控件统一，保留预设色块和原配置含义|高：不得把正文预设当UI硬编码替换|
|替换规则：[replace_rule_page.dart](../../lib/ui/settings/replace_rule_page.dart) 136、196；[编辑页](../../lib/ui/settings/replace_rule_edit_page.dart) 107|继承；固定规则标签色，编辑保存按钮primary底却固定白字|列表、_ImportDialog、编辑／预览|高：深色浅蓝白字对比风险；规则内容、结果预览不变|
|全局章节规则及编辑弹窗：[txt_toc_rule_settings_page.dart](../../lib/ui/settings/txt_toc_rule_settings_page.dart) 477、553、655|继承；作用域／状态和导入错误固定色|拖动列表、规则标签、导入和编辑弹层|高：排序、编译、测试样本与识别范围|
|阅读统计：[reading_stats_page.dart](../../lib/ui/reader/reading_stats_page.dart) 296、520|继承；彩色统计、固定蓝柱和灰标签|图表／统计语义，区别数据系列与UI强调|中：筛选和清空记录；不得为风格重算统计|
|日志：[log_viewer_page.dart](../../lib/ui/settings/log_viewer_page.dart) 88|继承；普通黑字、红橙浅底|等级色和等宽文本对比|低：保留过滤、导出与复制|
|隐私弹窗：[privacy_mode_dialog.dart](../../lib/ui/privacy/privacy_mode_dialog.dart) 13、112、232、318|标准AlertDialog基本继承；错误取colorScheme|只验焦点、窄窗与四态配色|高：解锁、冷却、密码和清空，不能改变验证／遮罩语义|
|既有朗读相关设置／控制界面：[tts_engine_page.dart](../../lib/ui/settings/tts_engine_page.dart)、[tts_control_bar.dart](../../lib/ui/reader/tts_control_bar.dart)|继承＋固定黑白／蓝灰；包含引擎编辑独立路由和设置弹层|仅登记现存视觉边界；后续若纳入通用主题，只改控件外观|高：保留现有行为；本规划不研究或新增声音能力|
|既有原生桌面浮窗：[lyrics_overlay.dart](../../lib/ui/reader/lyrics_overlay.dart) 30、343|独立进程及独立外观偏好，不在Flutter Theme下|作为明确例外，是否另行适配待确认|高：不得因主主题覆盖用户浮窗样式或扩展原生协议|
|共用解码与布局辅助：[source_decoded_image.dart](../../lib/ui/widgets/source_decoded_image.dart)、[percentage_slider_row.dart](../../lib/ui/reader/widgets/percentage_slider_row.dart)、[desktop_book_drop.dart](../../lib/ui/bookshelf/desktop_book_drop.dart)|无自身固定配色；占位由调用页传入，后两者非独立页面|复用原实现，不新增同类组件|中：图片来源／缓存、滑块回调、拖入监听归属保持|

## 5. 弹窗、菜单与动态入口补充

这些入口大多不是路由表注册项，已按创建位置检查；不能只遍历主导航四页。

|入口|已有主题参与及剩余处理|行为保护|
|---|---|---|
|主窗添加书籍面板、导入进度、关于；书架右键底部面板、单书分组、批量移组／删除、单书删除|默认Sheet／AlertDialog／SimpleDialog继承；局部标题、红反馈和行样式需统一；保留底部面板形态|取消不执行导入／删除，不变更作用域|
|详情加载／重试／换源；搜索历史清空；分组编辑／删除；Web导入来源选择|默认主题＋本地行样式；部分固定宽高需验证缩放|保留Future、返回值、临时控制器及关闭方式|
|书源导入／导出／删除、编辑诊断与测试结果、Cookie输入、规则订阅增删|通用主题只覆盖外层；诊断内容、状态色和固定尺寸需逐项检查|网络测试仅用户触发，主题变化不得重发请求；登录输入不丢失|
|订阅新增／编辑／JSON导入、来源操作菜单、文章操作；RSS添加／删除／已读清空|标题／按钮可继承，内部状态区存在硬编码|批量清空和已读写入条件保持|
|设置所有滑块／纸色／布局／列数／排序／缓存期限、恢复／清空；规则导入编辑；统计清空和隐私四类弹窗|标准主题有基础覆盖；自行指定颜色、边界和尺寸优先逐处审查|纸色及背景图片预览保留，危险操作确认语义不变|
|阅读编码、更多、购买章节确认、批量缓存、设置面板、选区工具条、定位Overlay|上下工具栏已改；其余混合继承与固定色|主题切换保留打开状态、当前Tab、计时器、焦点及任务；不调整正文Painter高亮|
|下拉、Chip、Tooltip、SnackBar、进度条、滚动条、焦点和错误／禁用状态|已配部分组件主题；未配项按默认Theme继承，仍需状态矩阵，不能只验证AlertDialog|不缩小命中区或改变键盘操作|
|系统文件／字体选择器、系统标题栏、外部浏览器、第三方网页|不属于Flutter主Theme覆盖范围|保留系统和网页自身行为；只统一宿主入口|

订阅文章HTML由[subscription_content_document.dart](../../lib/model/subscription/subscription_content_document.dart) 7行生成，保留源style，未接收主题参数。网页内容不可因“全页面”要求机械染色。也没有查到MaterialApp命名路由表；主界面采用IndexedStack，次级页主要使用MaterialPageRoute，阅读提示使用OverlayEntry。

## 6. 正文隔离核实与实施闸门

- `setAppDarkMode`及`setAppVisualProfile`不改_globalConfig字段；`getBookConfig`仍只注入正文isNightMode。阅读页`_onGlobalConfigChanged`会接通知，但`_requiresRepagination`只比较排版字段；第一阶段已有“纸色不变且ReadView.page同一对象”回归。单书模式会异步重读配置，新增主题不应另造初始化过程。
- [ReadConfig](../../lib/ui/reader/page_entities/read_config.dart) 74行的effective颜色，以及[TextPagePainter](../../lib/ui/reader/painter/text_page_painter.dart) 127行的图片显示均由正文配置控制。正文主动夜间会隐藏图片，图片路径和日间纸色保留；不能把这种既有正文操作误写成应用主题覆盖。
- 不完全符合的是外围呈现和持久化链路：白色ReaderDrawer、浅底_SettingsPanel、黑色选区／搜索条、缺失备份键及启动默认主题。先解决这些外壳问题，不重写分页、ReadView、翻页或单书存储。
- 阶段A先建立共享规则（相当于C的基础部分）：现有ColorScheme槽位＋少量展示ThemeExtension，补readingAction、状态文字／底及必要的原主题差异；统一6／8／12圆角、控件状态、密度。原分支也提供合法默认值，禁止页面散落`isLiquid ? 常量 : 常量`。不做全局Color替换，白字覆盖封面、正文预设、漫画／视频画布、图表数据色应逐类保留或评审。
- 阶段B按“详情＋搜索发现→阅读侧栏／外围→书源工具→订阅／设置”分批；每批同时验原／Liquid浅深。阶段C清理剩余弹窗／菜单及重复局部样式。A中准备规范，B中即时回归，D做最终Windows矩阵，避免最后才发现全局组件波及其他页。
- 可复用测试：`test/ui/theme/app_theme_test.dart`、`test/providers/read_config_provider_appearance_test.dart`、`test/model/backup_service_test.dart`、`test/ui/main_page_navigation_test.dart`、`test/ui/bookshelf/quiet_library_bookshelf_test.dart`、`test/ui/reader/read_menu_layout_test.dart`，以及现有search、reader_drawer、rule_form_editor、隐私切库、订阅内容测试。现测试未完整覆盖新主题身份、迁移歧义、备份外壳键和首帧，无全页面已完成的结论。
- 后续验收必须补：四种“体系×明暗”组合往返及重启；新旧备份／未知值／部分写失败；公共私密切换；宽／中／窄窗口与真实DPI；已有真实书架／长书名；表单未保存内容、搜索请求次数、滚动和多选不丢失；正文全局／单书纸色、图片及分页不变；弹层打开时切主题。先自动化，再保存真实Windows截图。WebView和原生浮窗单列验收，不能以HTML原型代替。

前次规划未启动应用或构建，未新增功能测试，也未修改用户偏好、书库及发布物。前次文档交付终态见本地build/liquid-independent-plan-20261111/git-delivery.json；推送钩子的基线检查不代表新主题已经实施或验收。

## 7. 外部审核补充：材料关系与事实定位

本节与后续表格中的**事实**来自当前源码及Git差异；**既有测试**只表示已有断言与此前执行记录；**风险推断**没有等同于实机复现；**建议／待确认**不是产品现状。

|材料|适用范围及冲突处理|
|---|---|
|phase2-b/REPORT.md、VISUAL_SPEC.md、GALLERY.html、prototype/index.html|187时的设计参考。规范、图册与原型写“全局明暗联动”，属于旧实现描述；188外壳已独立。深壳暖纸这个原则已进入188，但候选图中的全部阅读外围样式仍未实施。|
|implementation-b1/REPORT.md、VALIDATION.json|188实现和验证记录：主窗、书架、通用控件及上下阅读工具栏；不是全页面适配证明。历史文字“等待体验”由用户本轮“初步认可”补充，但不能据此补称全部DPI、长时交互已通过。|
|INDEPENDENT_THEME_PLAN.md、第1–6节|以188为代码基线的前次规划；原主题未完整保存、备份遗漏和启动风险仍成立。迁移选择在本轮第9节重新比较，原“暂保B”不是批准结论。|

B规范仍是暖灰／灰紫实色表面、蓝色交互、局部橙色阅读操作，6／8／12圆角；保持0.7整卡比例、原网格公式、960／1180导航断点和56／72阅读定位行。**橙色阅读操作属于设计规范，当前详情阅读按钮仍为通用蓝色**，不计入188已完成项。浅／深需共用结构和语义，正文、封面白字、图表系列色、漫画／视频画布不机械替换。

|编号|真实位置、类／方法|判断及证据等级|
|---|---|---|
|E1|[app_theme.dart](../../lib/ui/theme/app_theme.dart):7 `AppVisualProfile`，79 `defaultProfile`，93 `_themeCache`，107 `_build`，131 `_quietLibrary`，503 `profileSeedColor`|事实：只有旧三外观，无original/liquid；quiet分支被替换，其他两分支仍fromSeed。与`git show 3d84ec0c:lib/ui/theme/app_theme.dart`对比可恢复旧视觉；不能回滚整个188。|
|E2|[read_config_provider.dart](../../lib/providers/read_config_provider.dart):120 `ReadConfigProvider.load`，206 `_save`，269 `_parseAppVisualProfile`，276 `setAppVisualProfile`，284 `setAppDarkMode`|事实：profile持久化为枚举name；缺失／未知字符串回退quiet，明暗缺失回退night。类型错误进入整个load的catch，可能保留部分已赋值字段且不通知。save逐键写，未检查set返回bool，异常仅日志；setter仍通知，不能承诺写失败可见或原子保存。|
|E3|[settings_page.dart](../../lib/ui/settings/settings_page.dart):68 深色开关，636 `_SettingsPageState._showAppAppearancePicker`|事实：现外观列表遍历三profile；可在原入口增加体系选择并保留原三项，不需要新增主导航。列表种子色预览不能准确代表独立两体系。|
|E4|[main.dart](../../lib/main.dart):89 `main`，166 `PrivacySessionRoot`，188 `_PrivacySessionRootState`，243 `_switchDatabase`，413 `_DatabaseSwitchingApp`，439 `AppDataScope`，479 `_LegadoAppState.build`|事实：先默认等待页，再作用域内异步load，再正式主题；等待页用于启动和切库。首帧视觉闪变属于风险，未测时长。详细时序见第10节。|
|E5|[read_config_provider.dart](../../lib/providers/read_config_provider.dart):390 `_bookConfigPrefix`、397 `getBookConfig`、461 `updateBookConfig`；[read_page.dart](../../lib/ui/reader/read_page.dart):4061 `_onGlobalConfigChanged`、4078 `_applyReaderConfig`、5282 `_requiresRepagination`|事实：外壳setter不改globalConfig；单书读取只注入正文night，外壳通知仍会到阅读页；排版字段不变则不重排。既有[Provider测试](../../test/providers/read_config_provider_appearance_test.dart):59、98与[阅读测试](../../test/ui/reader/read_menu_layout_test.dart):119证明选定普通场景，不覆盖全部异常恢复路径。|
|E6|[backup_service.dart](../../lib/model/backup_service.dart):70 `_isSettingKey`、75 `backupData`、106 `collectBackupData`、118 `_collectSettings`、130 `restoreData`、162 `restoreBackupData`、246 `_restoreSettings`、267 `clearAllData`|事实：导出数据表＋settings；DB事务成功后才逐键写偏好，不在同一事务。字段及缺口见第8节。|
|E7|[settings_page.dart](../../lib/ui/settings/settings_page.dart):323、372、388、399|事实：设置页使用当前资料库备份／恢复；恢复成功后刷新各Provider，最后`readConfigProvider.load()`。偏好全局共享，UI的“仅公共／隐私资料库”不能解释为外观也隔离。|
|E8|[bookshelf_provider.dart](../../lib/providers/bookshelf_provider.dart):496、500 `_loadSettings`、520 `_saveSettings`|事实：网格／列表、列数、排序独立保存，均未进BackupService白名单；不属于主题身份，但关系到外观恢复和密度。|

## 8. 备份、恢复与完整字段清单

以下范围是**外壳身份、阅读视觉与书架显示偏好**，不是全应用设置审计。现有非主题业务设置范围保持，不在本轮研究内。

|字段／类型|188现状|未来处理建议|
|---|---|---|
|`app_visual_profile` String|旧版本已有，当前三枚举name；被当作前缀匹配收集／恢复|保留原值；原主题三外观完整保留。改为精确键需兼容已知合法值，不能无条件吞入同前缀未知字段。|
|`app_dark_mode` bool|188新增，外壳明暗；**导出和恢复都遗漏**，clear也不清理|纳入主题精确白名单及用户主动清空；不利用clear迁移。旧包缺键保留目标端已有外壳明暗。|
|`night_mode` bool、`use_global_config` bool|已收集／恢复／清空|保留正文语义，不通过外壳迁移改值。|
|`config_*`，26项，见下表|均按前缀收集；除预设列表外可按标量恢复|逐类型校验；不能将正文实际色样改成外壳令牌。|
|`book_cfg_<hash>_<suffix>`，22项后缀|单书配置在SharedPreferences；**均不收集／恢复／清空**|这是已有缺口。补齐需要确认作用域：不能把全局prefs里其他资料库书籍的单书配置泄露进“仅当前库”备份。保留键和hash算法，另测同设备／跨设备恢复，不在主题迁移中重键。|
|`bookshelf_view_mode`、`bookshelf_grid_columns`、`bookshelf_sort_mode`，均int|书架偏好**均遗漏**；当前重启可读，但备份不能移机恢复|是否补齐作为完整外观备份的范围决策；保持原枚举索引与列数含义。|
|拟增`app_theme_type` String：original／liquid|不存在|明确选择后保存；识别前不自动写Liquid。|
|拟增`app_theme_migration_version` int：首版建议1|不存在；可选但建议用于识别部分提交|最后写确认版本，保存失败不宣告完成；较新未知版本只读保留。标记不是原子性保障，仍须校验完整字段组。|

全局26项均位于`ReadConfigProvider`，正文外壳分离不改变它们：

|类型|精确键|
|---|---|
|double（7）|`config_font_size`、`config_line_height`、`config_paragraph_spacing`、`config_letter_spacing`、`config_padding_h`、`config_padding_v`、`config_bg_image_opacity`|
|String（5）|`config_font_family`、`config_bg_image_path`、`config_indent_source`、`config_line_height_source`、`config_paragraph_spacing_source`|
|List<String>（1）|`config_bg_image_presets`|
|bool（5）|`config_enable_justify`、`config_enable_indent`、`config_enable_text_styles`、`config_font_bold`、`config_font_italic`|
|int（8）|`config_text_color`、`config_background_color`、`config_flip_style`、`config_progress_display`、`config_preload_count`、`config_manga_page_mode`、`config_manga_preload_count`、`config_manga_auto_page_interval`|

单书前缀由`bookUrl.hashCode.toRadixString(36)`生成，后缀22项：double＝`fontSize,lineHeight,paraSpacing,letterSpacing,padH,padV,bgImageOpacity`；String＝`fontFamily,bgImage,indentSource,lineHeightSource,paragraphSpacingSource`；bool＝`justify,indent,enableTextStyles,fontBold,fontItalic`；int＝`textColor,backgroundColor,flipStyle,progressDisplay,preloadCount`。这些原始键需保留，不能把缺失误当作应删除。

**新增证据**：`_collectSettings`会收集`config_bg_image_presets`列表，但`_restoreSettings`仅处理bool/int/num/String，静默跳过列表；因此即使补上app_dark_mode也不能宣称阅读外观完整往返。背景图片和字体目前只保存路径／名称，JSON不打包外部文件；跨设备缺图不等于偏好应重置。以上为源码确认，没有在真实用户数据上试恢复。

**全部入口关系**：设置页备份＝`backupData→collectBackupData→_collectSettings→JSON→FilePicker.saveFile`；恢复＝`restoreData→JSON解析→restoreBackupData→DB事务→_restoreSettings→设置页Provider.load`；历史扁平和version/data包装由`_extractPayload:211`接收。`version`来自数据库schemaVersion，不能据此推断187／188或主题选择。当前lib内只有设置页调用产品备份入口；检索未发现自动备份／WebDAV调用链。书源、规则和订阅JSON导入导出属于领域数据，不是外观备份，不应偷偷混入主题字段。若后续新增自动备份，必须复用同一收集／恢复契约，本轮不新建该能力。

**旧包恢复建议**：仅覆盖包内合法字段，缺新主题键保留目标端已确认体系；缺app_dark_mode保留目标端当前外壳值，若尚无有效值则在应用包内night_mode前固定当前外壳解析值，避免正文恢复带动外壳。目标端也未确认体系则走第9节选择，不推断。新格式完整包恢复应回读验证type/profile/dark/确认版本；未知值保留原始数据并提示，不能把DB已成功但偏好部分失败报告成全部成功。偏好与DB非原子是现有风险，建议预校验设置、报告部分成功，不为主题重做整个备份事务系统。

**必须补的测试**：新旧扁平／包装格式；原三profile×明暗及Liquid×明暗往返；旧包缺键／目标有无显式选择；未知String／错误类型／null／部分写失败／重复恢复；列表预设恢复及缺图路径保留；单书作用域和书架密度（若批准纳入）；公共／私密恢复不越界；恢复后Provider与首帧快照一致；主动清空范围；导入／导出入口复用同一契约。现[backup_service_test.dart](../../test/model/backup_service_test.dart):149只覆盖bool/double/String等标量，:210验证DB事务失败，不能证明偏好原子性或新字段完整。

## 9. 迁移策略比较与本轮推荐修订

无法自动区分的事实：187与188都保存quietLibrary；188的load只读，不写app_dark_mode；包内version是DB版本；空设置也可能是旧用户缺省或旧备份。**“保持每个旧版本原样、无需询问、决不替旧用户选Liquid”三者无法同时保证。** 当前这位用户已认可B，是产品决策依据，但程序无法从其他用户配置读取这段认可。

|候选|可实现方式|代价与约束|
|---|---|---|
|M1 缺新键全部归原主题|保留旧profile，恢复旧原主题样式|不替旧用户选Liquid；188 quiet用户却会失去已认可B。与当前要求冲突，不推荐。|
|M2 暂保当前B，稍后确认|precision/modern归原；quiet先画B、不立即写新类型，外观设置再确认|这是前次候选，保188效果但直升旧版quiet会先看到B；不写键仍是视觉切换，**不满足本轮严格“未经同意不自动切Liquid”要求**。|
|M3 不确定时先明确选择（推荐）|已确认新键直接恢复；已知precision/modern按原profile；quiet、缺省、损坏／冲突记录在首次功能页之前显示简短选择，明确“原主题”和“保留当前静水书房（Liquid）”，点击预览再确认；无预选提交|能避免误判和静默回退；成本是一项首次确认。关闭选择不写配置、不自动进入另一体系，允许退出后再选。原三种样式可供选择且原profile值保留。此引导尚未获批准、未实施。|

新安装建议默认原主题的quiet浅色，但缺省记录本身不能证明全新安装；没有可靠首次安装来源时与M3使用同一入口，原主题可作为推荐文案，不能自动确认。明确保留当前B的188用户选Liquid后效果不回退。所谓“原有行为”指路由、功能、密度和偏好；**不恢复187外壳带动正文的联动**，它与当前正文独立原则冲突。

建议加载先用`prefs.get`逐字段检查类型、合法枚举和schema，构造完整只读快照再应用；未知值保留、不删除、不直接_save默认正文。已有合法type但确认版本缺失时可预览该选择并提示未完整保存，不重新猜为另一体系；标记已写但type非法时不算完成。持久化按序串行、检查返回值和回读，确认标记最后写，失败显示反馈并保留可恢复信息。只保存外观字段，避免现行_save同时写全局正文带来未加载覆盖；不更改正文存储模型。此为拟议协议，异常测试通过前不称无损迁移。

明暗建议继续共用app_dark_mode，体系切换只换风格，不改变明暗；原三profile与Liquid共8个基本视觉组合需要验收。若用户要求每体系各记忆明暗，新增字段及迁移／备份矩阵需再评审，不在本轮暗增。

## 10. 启动主题：准确时序与最小改造建议

事实链路：`main:89→PathUtils.ensureDirectories:145→LogConfig.init:148→CloseDiagnostics.initialize:149→WindowUtils.initWindow:152→PrivacyModeProvider.initialize:156→runApp:157`。日志初始化[logger.dart](../../lib/utils/logger.dart):348 `LogConfig.init`和[privacy_mode_provider.dart](../../lib/providers/privacy_mode_provider.dart):47 `initialize`都会先获取SharedPreferences；**偏好实例可能已就绪，但尚未把外观解析到ReadConfigProvider**，不是每次首帧都必然再读一次磁盘。

`_PrivacySessionRootState`初始`_isSwitchingDatabase=true`（main:195），`initState:201`调用`_switchDatabase:243`，其中`:263 await WidgetsBinding.instance.endOfFrame`使等待页先参与第一帧。`:420 MaterialApp`未传theme，是真实源码缺口。临时阅读进度恢复完成后才创建`AppDataScope`；`:460`懒创建ReadConfigProvider并启动异步load，Consumer读取默认浅色quiet，load的`:199 Future.delayed(Duration.zero)`后才通知。是否实际出现可见浅色帧以及持续多久仍需逐帧／Windows验收，不能只用函数时序宣称已复现。

[WindowUtils.initWindow](../../lib/utils/window_utils.dart):20在runApp前调用，但`:33`异步安排`_showMainWindow:67`，ready-to-show依赖Flutter首帧；**不能把它改成runApp前等待窗口显示**。`main:214`记录的firstFrameMs也可能只是等待页首帧，不是书架内容或最终主题就绪时间。

建议C：利用已获得的prefs缓存，在runApp前只解析少量外观键，形成无正文数据的快照，传给PrivacySessionRoot、_DatabaseSwitchingApp和新建ReadConfigProvider；后者完整load复用解析结果，避免默认值回跳。只保留外观快照在资料库作用域之外，通过外观setter／恢复完成显式更新它；不把整个ReadConfigProvider或阅读／搜索Provider搬出切库作用域。数据恢复及切库错误／重试必须使用最新快照，禁止旧缓存覆盖新偏好。

外观读取失败或超时：给出可重试的有限引导，不把默认值落盘，不无限等待；候选超时阈值须依据实测确定。M3未决时先显示简短选择再进入功能页，用户选择耗时应单列，并分别记录引导就绪与功能页就绪时间。保留当前路径、窗口及资料库初始化顺序，只增加小型解析／传参；若实现必须改动隐私生命周期则停止扩项。验证首个功能页与持久化选择一致、等待／错误页同主题、慢偏好和损坏类型可退出、首帧及内容就绪耗时不显著退化；不以隐藏长时间空窗掩盖闪变。

## 11. 可执行的分阶段审核门槛（尚未获实施授权）

顺序建议为“先审核B迁移决策→A与E基础规范→B持久化→C启动→D逐页并同步E控件→F总验收”。B决策必须先于编码；E基础若放到页面之后会导致重复样式。A/B/C须作为完整最小闭环验证后才可发布，不能发布无迁移身份的主题工厂。

|阶段|范围与依赖|主要风险|必须测试|用户实际体验|
|---|---|---|---|---|
|A 独立主题|AppTheme、AppLayoutTokens／少量语义扩展、ReadConfigProvider接口、main和外观选择器；书卡、搜索间距、工具栏按令牌分派。依赖迁移决策；原主题参考3d84ec0c，保188正文隔离|仅换seed恢复不完整；新页面Key丢状态；缓存冲突|原三外观×浅深＋Liquid×浅深工厂、对比度、同Widget树／导航状态、现B截图回归|需要；与B/C闭环后确认B未退化、原三种可选|
|B 兼容／备份|外观load/save、BackupService、恢复后重载与确认入口；参照第8/9节，不改DB结构|默认正文落盘；部分成功误报；旧用户误归类；单书偏好越库|字段类型、旧包缺键、新包往返、部分写失败、重启、公共私密与恢复快照；未纳入范围必须明确标记|需要；先确认M3和默认值，再体验首次选择及重启|
|C 启动一致|main外观快照及等待／错误页、Provider种子值；依赖A/B解析契约|阻塞启动、快照过期、隐私生命周期变化|延迟／异常偏好、首帧及正式主题、切库重试、恢复后新快照、启动耗时|需要；Windows冷启动、热启动、切库观察|
|D 页面接入|第4/5节逐项：详情／搜索发现→阅读侧栏外围→书源工具→订阅设置；只改展示|控制器重建、请求重复、56/72定位偏移、未保存表单丢失|每批原／Liquid浅深，滚动、多选、目录／书签、搜索次数、表单保存、任务取消、正文纸色与分页不变|每批需要；真实内容、宽中窄与DPI|
|E 控件统一|A先定义颜色、6/8/12圆角、焦点／hover／pressed／disabled；D复用，最终扫弹层／菜单／Overlay|浅蓝白字对比差；焦点不见；局部主题未继承；危险操作语义改变|打开弹层时换主题、键盘Tab/Esc/焦点返回、错误禁用状态、长文本／窄窗、取消不执行动作|需要；随D检查，不单开整套界面|
|F 最终回归|整合现有Provider/主题/阅读/备份测试＋真实Flutter组件渲染＋Windows Release；依赖A–E完成|把模拟DPI或原型当实机；首帧、性能和旧偏好未覆盖|八个“体系／外观×明暗”基本组合，重启／备份／恢复，真实书架和长书名、正文／图片／单书、长时滚动和资源回收；分析、全量测试、Windows构建|必须；通过后才允许推进下一批或发布|

原版本主流程是IndexedStack＋MaterialPageRoute，Overlay和私有动态文章路由已在第4/5节登记；无入口的BookSourceMigrationPage仅记录不新增入口。系统标题栏／文件选择器、网页源CSS、漫画／视频画布及原生浮窗保持明确例外；不把“全页面”误解为所有像素必须同色。

本轮只读补证与文档整合，不启动GUI、不新增产品测试、不构建、不写用户偏好。推送沿用现有钩子并隔离运行；完整文档校验、保护哈希、Git提交及推送终态保存在`build/liquid-external-review-20261111/`，这些本地交付证据不作为新功能已经完成的证明。

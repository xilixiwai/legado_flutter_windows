# 独立 Liquid 主题：页面清单与核查证据

本文件是[1500字内主报告](INDEPENDENT_THEME_PLAN.md)的核查附件。基线为2026-11-11的 `33bef799f0f73aee0f28191e187e306f527a00a3`，产品 `1.0.92+188`；比较基准为父提交 `3d84ec0c`。以下是源码核查和后续建议，不是本轮实施或运行验收结果。用户已初步认可第一阶段；本轮不重新设计其外观。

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
|[配置Provider](../../lib/providers/read_config_provider.dart)，120、205、276行；[设置](../../lib/ui/settings/settings_page.dart)，68行|新增app_dark_mode，旧night_mode留给正文。保存仍在同一_save中写外观及阅读配置；新增外观类型可沿用Provider，无需另造状态体系。|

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

本轮未启动应用或构建，未新增功能测试，也未修改用户偏好、书库及发布物。文档交付沿用Git推送钩子的既有基线检查，其结果不代表新主题已实施或验收；终态见本地build/liquid-independent-plan-20261111/git-delivery.json。交付后停止，等待对迁移策略、原主题视觉基准和内容边界的审核。

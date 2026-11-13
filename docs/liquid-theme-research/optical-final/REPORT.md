# 光汐 V1 主要页面收尾 · 1.0.103+199

本轮仅在 codex/liquid-optical-study / build/codex-liquid-study 开发；视觉基线仍为 fff580ed。正式主区、dist、BAT、1.0.96+192 日常EXE和真实数据均未更新。

- 详情：环境背景、无封面回退、信息标签与书源面板接入现有V1材质；有封面保留原图与遮罩，收起后导航图标恢复适当颜色。
- 搜索：独立搜索与结果补齐主题作用域；嵌入发现时复用其环境，列表/网格、空/错/加载行为不变。
- 目录：独立目录和阅读侧栏统一分组、选中、辅助文字、搜索命中等层次；保留固定行高、定位、排序、回调和密集列表结构。原生检查发现透明Material叠加旧投影形成灰底，已仅移除光汐重复投影，沿用玻璃面板自身阴影。
- 阅读设置：统一面板、平面分组、选项和菜单；纸张/背景图片/字体预览仍显示真实配置，正文与分页逻辑不变。

真正书源编辑的URL已从生产书源列表入口复核，并补充浅深默认、悬停、焦点和输入证据。它通过局部OpticalBusinessPage继承由businessFieldFill令牌生成的InputDecorationTheme，无独立深蓝填充；本基线未复现用户所述问题，因此不改色、不宣称进行了URL修复。文章样式、书源类型下拉与搜索栏对齐无回归。

四页132组同条件前后图中，旧四主题64/64逐像素一致；此前业务页/控件/生产书架98/98与已归档验收图一致，46项输入边界一致。覆盖光汐浅深、640宽125%、长文本、封面收起、当前章节、搜索命中、表单焦点、下拉展开以及空/错/加载。截图为真实Flutter组件；正文搜索的无显式字体RichText在tester下出现测试字体方块，其字形以Windows Release侧栏补证为准，不将测试字体异常当作产品修复。

专项67通过；全量1622通过、21环境跳过、0失败；严格lib与本轮工具分析0问题，编码扫描通过。独立Release两处版本1.0.103+199、32文件哈希一致。原生EXE本机合成书源验证12条搜索结果、详情和240项目录通过；保存/新进程恢复光汐深色与24项阅读字段一致。真人鼠标、实书与长时阅读仍待用户最终验收。

1573项保护文件及主区分支/HEAD/status一致。原治理规范、日志段落、空间脚本保留且不提交；不新增仓库副本或Bundle，结束时清理本轮再生成缓存，最终空间见 build/optical-final/evidence/space-final.json（5GB门禁）。提交与远端一致性见同目录git-delivery.json。

验收入口：tool/optical_final/run_development.ps1；需要浅色初始界面时加 -ResetAppearance。使用独立native-sandbox，发现搜索“山海”可检查完整路由，不连接真实书源。EXE必须通过此入口启动，不能从正式BAT启动验收。

关键证据（相对隔离工作树）：

- build/optical-final/evidence/comparison-light.jpg、comparison-dark.jpg
- build/optical-final/after/optical-light-source-url-focus.png（另有默认/悬停/输入及深色）
- build/optical-final/after/optical-dark-settings-typography-narrow125.png
- build/optical-final/native-sandbox/evidence/optical-dark-reader-search-native.png
- build/optical-final/evidence/pixel-comparison.json、regression-comparison.json

本轮止于开发验收；不再安排无明确收益的UI微调。待全局实际验收后进入EPUB性能专项。

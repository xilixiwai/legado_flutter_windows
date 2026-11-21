import 'package:drift/drift.dart';

/// 订阅源表（源仓库类网站，用于浏览和导入书源/订阅源）
class SubscriptionSources extends Table {
  // ===== 基本信息 =====
  TextColumn get sourceUrl => text()();
  TextColumn get sourceName => text().withDefault(const Constant(''))();
  TextColumn get sourceIcon => text().nullable()();
  TextColumn get sourceGroup => text().nullable()();
  TextColumn get sourceComment => text().nullable()(); // 源注释
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  IntColumn get lastUpdateTime => integer().withDefault(const Constant(0))();
  IntColumn get customOrder => integer().withDefault(const Constant(0))();
  TextColumn get header => text().nullable()();
  TextColumn get variable => text().nullable()();
  TextColumn get variableComment => text().nullable()(); // 变量说明
  TextColumn get sortUrl => text().nullable()(); // 排序URL（多源切换）
  TextColumn get jsLib => text().nullable()(); // 共享 JavaScript 库
  TextColumn get concurrentRate => text().nullable()(); // 请求限流声明

  // ===== 登录认证 =====
  TextColumn get loginUrl => text().nullable()();
  TextColumn get loginUi => text().nullable()();
  TextColumn get loginCheckJs => text().nullable()();

  // ===== WebView 配置 =====
  BoolColumn get singleUrl => boolean().withDefault(const Constant(false))();
  BoolColumn get enableJs => boolean().withDefault(const Constant(false))();
  BoolColumn get enabledCookieJar =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get loadWithBaseUrl =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get cacheFirst =>
      boolean().withDefault(const Constant(false))(); // 缓存优先
  BoolColumn get preload =>
      boolean().withDefault(const Constant(false))(); // 预加载
  BoolColumn get showWebLog =>
      boolean().withDefault(const Constant(false))(); // 显示Web日志
  TextColumn get injectJs => text().nullable()(); // 注入JavaScript
  TextColumn get jsUrlInterceptor => text().nullable()(); // JS URL拦截器
  TextColumn get style => text().nullable()(); // 样式
  IntColumn get articleStyle =>
      integer().withDefault(const Constant(0))(); // 文章样式

  // ===== 文章列表规则 =====
  TextColumn get articleListRule => text().nullable()();
  TextColumn get articleTitleRule => text().nullable()();
  TextColumn get articleDescriptionRule => text().nullable()(); // 文章描述
  TextColumn get articleContentRule => text().nullable()();
  TextColumn get articleUrlRule => text().nullable()();
  TextColumn get articleImageRule => text().nullable()(); // 图片规则
  TextColumn get articleTimeRule => text().nullable()();
  TextColumn get articleNextPageRule => text().nullable()(); // 列表分页

  // ===== 内容处理 =====
  TextColumn get coverDecodeJs => text().nullable()(); // 封面解密JS
  TextColumn get contentWhitelist => text().nullable()(); // 内容白名单
  TextColumn get contentBlacklist => text().nullable()(); // 内容黑名单

  @override
  Set<Column> get primaryKey => {sourceUrl};
}

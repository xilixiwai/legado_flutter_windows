import 'package:drift/drift.dart';

class Caches extends Table {
  TextColumn get key => text()();
  TextColumn get value => text().nullable()();
  IntColumn get deadline => integer().withDefault(const Constant(0))();

  /// 所属书籍的 bookUrl（明文）。历史数据与无主键关联的缓存（如 Web 服务
  /// 全局键）为 NULL——NULL 行永不参与自动清理。
  TextColumn get bookUrl => text().nullable()();

  /// 缓存类别：content / toc / rawHtml / image / wordcount / webbind /
  /// snapshot / chapterSnapshot。决定是否纳入自动清理范围。
  TextColumn get kind => text().nullable()();

  /// 最后一次命中读取的时间（毫秒）。自动清理的保留期以此为基准，
  /// 而不是创建时间。
  IntColumn get lastAccessAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {key};
}

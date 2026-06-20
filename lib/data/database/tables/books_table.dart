import 'package:drift/drift.dart';

class Books extends Table {
  TextColumn get bookUrl => text().withDefault(const Constant(''))();
  TextColumn get tocUrl => text().withDefault(const Constant(''))();
  TextColumn get origin => text().withDefault(const Constant('loc_book'))();
  TextColumn get originName => text().withDefault(const Constant(''))();
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get author => text().withDefault(const Constant(''))();
  TextColumn get kind => text().nullable()();
  TextColumn get customTag => text().nullable()();
  TextColumn get coverUrl => text().nullable()();
  TextColumn get customCoverUrl => text().nullable()();
  TextColumn get intro => text().nullable()();
  TextColumn get customIntro => text().nullable()();
  TextColumn get charset => text().nullable()();
  IntColumn get type => integer().withDefault(const Constant(0))();
  IntColumn get group => integer().withDefault(const Constant(0))();
  TextColumn get latestChapterTitle => text().nullable()();
  IntColumn get latestChapterTime => integer().withDefault(const Constant(0))();
  IntColumn get lastCheckTime => integer().withDefault(const Constant(0))();
  IntColumn get lastCheckCount => integer().withDefault(const Constant(0))();
  IntColumn get totalChapterNum => integer().withDefault(const Constant(0))();
  TextColumn get durChapterTitle => text().nullable()();
  IntColumn get durChapterIndex => integer().withDefault(const Constant(0))();
  IntColumn get durChapterPos => integer().withDefault(const Constant(0))();
  IntColumn get durChapterTime => integer().withDefault(const Constant(0))();
  TextColumn get wordCount => text().nullable()();
  BoolColumn get canUpdate => boolean().withDefault(const Constant(true))();
  IntColumn get order => integer().withDefault(const Constant(0))();
  IntColumn get originOrder => integer().withDefault(const Constant(0))();
  TextColumn get variable => text().nullable()();
  TextColumn get readConfig => text().nullable()();
  IntColumn get syncTime => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {bookUrl};

  // 移除 (name, author) 的唯一约束
  // 同名同作者的书籍可以从不同来源添加（在线书源、本地文件等）
  // 使用 bookUrl 作为唯一标识
}

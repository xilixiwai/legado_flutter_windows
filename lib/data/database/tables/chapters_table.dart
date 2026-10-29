import 'package:drift/drift.dart';

@DataClassName('BookChapterData')
class Chapters extends Table {
  TextColumn get url => text()();
  TextColumn get title => text()();
  BoolColumn get isVolume => boolean().withDefault(const Constant(false))();
  TextColumn get baseUrl => text()();
  TextColumn get bookUrl => text()();
  IntColumn get index => integer()();
  BoolColumn get isVip => boolean().withDefault(const Constant(false))();
  BoolColumn get isPay => boolean().withDefault(const Constant(false))();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get tag => text().nullable()();
  TextColumn get wordCount => text().nullable()();
  IntColumn get start => integer().nullable()();
  IntColumn get end => integer().nullable()();
  TextColumn get startFragmentId => text().nullable()();
  TextColumn get endFragmentId => text().nullable()();
  IntColumn get level => integer().withDefault(const Constant(1))();
  TextColumn get parentId => text().nullable()();
  TextColumn get variable => text().nullable()();
  TextColumn get imageUrls => text().nullable()(); // 漫画图片URL列表（JSON数组）
  BoolColumn get isFallback => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {url, bookUrl};

  @override
  List<Set<Column>> get uniqueKeys => [
    {bookUrl, index},
  ];
}

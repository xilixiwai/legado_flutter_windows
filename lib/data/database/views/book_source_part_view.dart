import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/book_sources_table.dart';

part 'book_source_part_view.g.dart';

@DriftAccessor(tables: [BookSources])
class BookSourcePartView extends DatabaseAccessor<AppDatabase>
    with _$BookSourcePartViewMixin {
  BookSourcePartView(AppDatabase db) : super(db);
}
// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_source_part_view.dart';

// ignore_for_file: type=lint
mixin _$BookSourcePartViewMixin on DatabaseAccessor<AppDatabase> {
  $BookSourcesTable get bookSources => attachedDatabase.bookSources;
  BookSourcePartViewManager get managers => BookSourcePartViewManager(this);
}

class BookSourcePartViewManager {
  final _$BookSourcePartViewMixin _db;
  BookSourcePartViewManager(this._db);
  $$BookSourcesTableTableManager get bookSources =>
      $$BookSourcesTableTableManager(_db.attachedDatabase, _db.bookSources);
}

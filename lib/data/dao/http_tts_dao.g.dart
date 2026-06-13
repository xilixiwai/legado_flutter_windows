// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'http_tts_dao.dart';

// ignore_for_file: type=lint
mixin _$HttpTtsDaoMixin on DatabaseAccessor<AppDatabase> {
  $HttpTTSTable get httpTTS => attachedDatabase.httpTTS;
  HttpTtsDaoManager get managers => HttpTtsDaoManager(this);
}

class HttpTtsDaoManager {
  final _$HttpTtsDaoMixin _db;
  HttpTtsDaoManager(this._db);
  $$HttpTTSTableTableManager get httpTTS =>
      $$HttpTTSTableTableManager(_db.attachedDatabase, _db.httpTTS);
}

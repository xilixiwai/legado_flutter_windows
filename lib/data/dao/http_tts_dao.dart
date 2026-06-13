import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/http_tts_table.dart';

part 'http_tts_dao.g.dart';

@DriftAccessor(tables: [HttpTTS])
class HttpTtsDao extends DatabaseAccessor<AppDatabase> with _$HttpTtsDaoMixin {
  HttpTtsDao(AppDatabase db) : super(db);

  Future<List<HttpTtsData>> getAllHttpTts() => select(httpTTS).get();

  Stream<List<HttpTtsData>> watchAllHttpTts() => select(httpTTS).watch();

  Future<HttpTtsData?> getHttpTtsByName(String name) =>
      (select(httpTTS)..where((t) => t.name.equals(name))).getSingleOrNull();

  Future<int> insertHttpTts(HttpTTSCompanion httpTts) => into(httpTTS).insert(httpTts);

  Future<bool> updateHttpTts(HttpTTSCompanion httpTts) => update(httpTTS).replace(httpTts);

  Future<int> deleteHttpTts(String name) =>
      (delete(httpTTS)..where((t) => t.name.equals(name))).go();

  Future<List<HttpTtsData>> getEnabledHttpTts() =>
      (select(httpTTS)..where((t) => t.enabled.equals(true))).get();

  Future<void> enableHttpTts(String name, bool enabled) async {
    await (update(httpTTS)..where((t) => t.name.equals(name)))
        .write(HttpTTSCompanion(enabled: Value(enabled)));
  }

  Future<void> importHttpTts(List<HttpTTSCompanion> httpTtsList) async {
    await batch((batch) {
      batch.insertAll(httpTTS, httpTtsList, mode: InsertMode.insertOrReplace);
    });
  }

  Future<void> deleteAllHttpTts() => delete(httpTTS).go();

  Future<void> updateLastUpdateTime(String name) async {
    await (update(httpTTS)..where((t) => t.name.equals(name)))
        .write(HttpTTSCompanion(
      lastUpdateTime: Value(DateTime.now().millisecondsSinceEpoch),
    ));
  }
}
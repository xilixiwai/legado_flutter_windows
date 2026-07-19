import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/search_provider.dart';

void main() {
  test('disposed search provider does not access a closed database', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final provider = SearchProvider(database);

    provider.dispose();
    await database.close();

    await expectLater(provider.deleteHistoryItem('keyword'), completes);
    expect(provider.searchHistory, isEmpty);
  });
}

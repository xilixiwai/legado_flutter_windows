import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';

void main() {
  group('ReadingSessionDao', () {
    test('per-book stats prefer latest non-empty book name', () {
      final sql = ReadingSessionDao.statsPerBookSql;

      expect(sql, contains('NULLIF(TRIM(s2.book_name), \'\')'));
      expect(sql, contains('ORDER BY s2.id DESC'));
      expect(sql, contains('LIMIT 1'));
      expect(sql, isNot(contains('MAX(NULLIF(book_name')));
    });
  });
}

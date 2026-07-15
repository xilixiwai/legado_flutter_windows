import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/model/explore_result_paginator.dart';

SearchBook _book(String id, {String origin = 'https://example.com'}) {
  return SearchBook(
    bookUrl: 'https://example.com/book/$id',
    origin: origin,
    originName: 'Example',
    name: 'Book $id',
  );
}

void main() {
  group('ExploreResultPaginator', () {
    test('keeps first appearance order while removing repeated URLs', () {
      final merged = ExploreResultPaginator.merge(
        [_book('1'), _book('2')],
        [_book('2'), _book('3'), _book('3')],
      );

      expect(merged.books.map((book) => book.bookUrl), [
        'https://example.com/book/1',
        'https://example.com/book/2',
        'https://example.com/book/3',
      ]);
      expect(merged.addedCount, 1);
      expect(merged.hasNewBooks, isTrue);
    });

    test('reports no new books when a source repeats a whole page', () {
      final merged = ExploreResultPaginator.merge(
        [_book('1'), _book('2')],
        [_book('1'), _book('2')],
      );

      expect(merged.books, hasLength(2));
      expect(merged.addedCount, 0);
      expect(merged.hasNewBooks, isFalse);
    });

    test('deduplicates by book URL for one discovery source', () {
      final merged = ExploreResultPaginator.merge(
        [_book('1')],
        [_book('1', origin: 'https://mirror.example.com')],
      );

      expect(merged.books, hasLength(1));
      expect(merged.hasNewBooks, isFalse);
    });
  });
}

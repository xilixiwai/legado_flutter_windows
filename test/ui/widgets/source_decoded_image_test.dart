import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/data/database/app_database.dart'
    show SubscriptionArticle, SubscriptionSource;
import 'package:legado_windows/ui/widgets/source_decoded_image.dart';

void main() {
  test('fromSearchBook maps search result fields into decode book context', () {
    final widget = SourceDecodedImage.fromSearchBook(
      imageUrl: 'https://example.com/cover.jpg',
      searchBook: const SearchBook(
        bookUrl: 'https://example.com/book/1',
        origin: 'https://example.com',
        originName: 'Demo Source',
        name: 'Demo Book',
        author: 'Demo Author',
        kind: 'fantasy',
        coverUrl: 'https://example.com/cover.jpg',
        intro: 'intro',
        type: 0,
        latestChapterTitle: 'Chapter 1',
        wordCount: '1000',
        originOrder: 7,
        variable: '{"token":"abc"}',
      ),
      source: const BookSource(bookSourceUrl: 'https://example.com'),
    );

    expect(widget.book.bookUrl, 'https://example.com/book/1');
    expect(widget.book.tocUrl, 'https://example.com/book/1');
    expect(widget.book.origin, 'https://example.com');
    expect(widget.book.originName, 'Demo Source');
    expect(widget.book.name, 'Demo Book');
    expect(widget.book.author, 'Demo Author');
    expect(widget.book.coverUrl, 'https://example.com/cover.jpg');
    expect(widget.book.variable, '{"token":"abc"}');
    expect(widget.source?.bookSourceUrl, 'https://example.com');
  });

  testWidgets('uses cached network image when coverDecodeJs is absent', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SourceDecodedImage(
          imageUrl: 'https://example.com/cover.jpg',
          book: Book(bookUrl: 'https://example.com/book/1'),
          source: BookSource(bookSourceUrl: 'https://example.com'),
        ),
      ),
    );

    expect(find.byType(CachedNetworkImage), findsOneWidget);
  });

  testWidgets(
    'uses cached network image for subscription images without decode JS',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SubscriptionDecodedImage(
            imageUrl: 'https://example.com/article.jpg',
            article: const SubscriptionArticle(
              sourceUrl: 'https://example.com/feed',
              title: 'Article',
              articleUrl: 'https://example.com/article/1',
              isRead: false,
              isStarred: false,
              publishTime: 0,
            ),
            source: const SubscriptionSource(
              sourceUrl: 'https://example.com/feed',
              sourceName: 'Example',
              enabled: true,
              lastUpdateTime: 0,
              customOrder: 0,
              singleUrl: false,
              enableJs: false,
              enabledCookieJar: false,
              loadWithBaseUrl: false,
              cacheFirst: false,
              preload: false,
              showWebLog: false,
              articleStyle: 0,
            ),
          ),
        ),
      );

      expect(find.byType(CachedNetworkImage), findsOneWidget);
    },
  );
}

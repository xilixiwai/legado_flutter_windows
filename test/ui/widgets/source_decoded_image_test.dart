import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/ui/widgets/source_decoded_image.dart';

void main() {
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
}

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/book_reading_progress.dart';

void main() {
  group('readable chapter positions', () {
    test('volume headings are excluded from numerator and denominator', () {
      final progress = ChapterProgress.fromEntries(const [
        (index: 0, isVolume: true),
        (index: 1, isVolume: false),
        (index: 2, isVolume: false),
        (index: 3, isVolume: true),
        (index: 4, isVolume: false),
        (index: 5, isVolume: true),
      ]);

      expect(progress.total, 3);
      expect(progress.effectiveIndexFor(0), 0);
      expect(progress.effectiveIndexFor(1), 0);
      expect(progress.effectiveIndexFor(2), 1);
      expect(progress.effectiveIndexFor(3), 2);
      expect(progress.effectiveIndexFor(4), 2);
      expect(progress.effectiveIndexFor(5), 2);
      expect(progress.effectiveIndexFor(1000), 2);
      expect(progress.effectiveIndexFor(-1000), 0);
    });

    test('raw indices determine positions even when input is not sorted', () {
      final progress = ChapterProgress.fromEntries(const [
        (index: 20, isVolume: false),
        (index: 3, isVolume: true),
        (index: 10, isVolume: false),
        (index: 40, isVolume: false),
      ]);

      expect(progress.total, 3);
      expect(progress.effectiveIndexFor(10), 0);
      expect(progress.effectiveIndexFor(20), 1);
      expect(progress.effectiveIndexFor(40), 2);
    });

    test('empty or structure-only directories have no readable total', () {
      for (final entries in [
        <({int index, bool isVolume})>[],
        [(index: 0, isVolume: true), (index: 1, isVolume: true)],
      ]) {
        final progress = ChapterProgress.fromEntries(entries);
        expect(progress.total, 0);
        expect(progress.effectiveIndexFor(20), 0);
      }
    });
  });

  group('P1 display boundaries', () {
    test('unknown and nonpositive totals hide progress', () {
      for (final total in [-20, -1, 0]) {
        expect(
          BookReadingProgress.calculate(chapterIndex: 10, totalChapters: total),
          isNull,
        );
      }
    });

    test(
      'unread is zero and a positive fraction below one percent stays visible',
      () {
        final unread = BookReadingProgress.calculate(
          chapterIndex: 0,
          totalChapters: 3000,
        )!;
        final started = BookReadingProgress.calculate(
          chapterIndex: 1,
          totalChapters: 3000,
        )!;
        expect(unread.label, '0%');
        expect(unread.value, 0);
        expect(started.label, '<1%');
        expect(started.value, closeTo(1 / 3000, 0.0000001));
        expect(
          BookReadingProgress.calculate(
            chapterIndex: 30,
            totalChapters: 3000,
          )!.label,
          '1%',
        );
      },
    );

    test('rounding or stale positions cannot display completion', () {
      for (final index in [995, 999, 1000, 9000]) {
        final progress = BookReadingProgress.calculate(
          chapterIndex: index,
          totalChapters: 1000,
        )!;
        expect(progress.label, '99%');
        expect(progress.value, 0.99);
      }
    });

    test(
      'negative positions clamp to zero and normal fractions retain rounding',
      () {
        expect(
          BookReadingProgress.calculate(
            chapterIndex: -1,
            totalChapters: 3,
          )!.label,
          '0%',
        );
        final progress = BookReadingProgress.calculate(
          chapterIndex: 2,
          totalChapters: 3,
        )!;
        expect(progress.label, '67%');
        expect(progress.value, closeTo(2 / 3, 0.000001));
      },
    );
  });
}

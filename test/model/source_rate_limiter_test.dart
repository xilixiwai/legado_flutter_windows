import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/source_rate_limiter.dart';

void main() {
  setUp(SourceRateLimiter.resetForTest);
  tearDown(SourceRateLimiter.resetForTest);

  group('SourceRateLimiter 不限流的情形', () {
    test('未声明 concurrentRate 时直接放行', () async {
      const limiter = SourceRateLimiter(sourceKey: 'https://a.com');
      final sw = Stopwatch()..start();
      await limiter.withLimit(() async => 1);
      await limiter.withLimit(() async => 2);
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(100));
    });

    test('concurrentRate 为 0 表示不限流', () async {
      const limiter = SourceRateLimiter(
        sourceKey: 'https://a.com',
        concurrentRate: '0',
      );
      final sw = Stopwatch()..start();
      await limiter.withLimit(() async => 1);
      await limiter.withLimit(() async => 2);
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(100));
    });

    test('没有书源 key 时不限流', () async {
      const limiter = SourceRateLimiter(concurrentRate: '300');
      final sw = Stopwatch()..start();
      await limiter.withLimit(() async => 1);
      await limiter.withLimit(() async => 2);
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(100));
    });

    test('格式无法解析时不限流，不应把请求卡死', () async {
      for (final raw in ['abc', '', '  ', '-1', '10/', '/1000', '0/0']) {
        SourceRateLimiter.resetForTest();
        final limiter = SourceRateLimiter(
          sourceKey: 'https://a.com',
          concurrentRate: raw,
        );
        final sw = Stopwatch()..start();
        await limiter.withLimit(() async => 1);
        await limiter.withLimit(() async => 2);
        sw.stop();

        expect(
          sw.elapsedMilliseconds,
          lessThan(100),
          reason: 'concurrentRate="$raw" 不该产生等待',
        );
      }
    });
  });

  group('SourceRateLimiter 间隔控制（纯数字）', () {
    test('两次请求之间至少相隔声明的毫秒数', () async {
      const limiter = SourceRateLimiter(
        sourceKey: 'https://a.com',
        concurrentRate: '300',
      );

      final sw = Stopwatch()..start();
      await limiter.withLimit(() async => 1);
      await limiter.withLimit(() async => 2);
      sw.stop();

      expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(280));
    });

    test('同一次配额内的嵌套调用不会自锁', () async {
      // 重试实现过去递归调用了带限流的外层包装，配额尚未释放就再次申请，
      // 间隔模式下会永远等待。这里钉住「不自锁」这个前提。
      const limiter = SourceRateLimiter(
        sourceKey: 'https://a.com',
        concurrentRate: '300',
      );

      final result = await limiter
          .withLimit(() async => 'ok')
          .timeout(const Duration(seconds: 2));

      expect(result, 'ok');
    });

    test('不同书源互不影响', () async {
      const a = SourceRateLimiter(
        sourceKey: 'https://a.com',
        concurrentRate: '500',
      );
      const b = SourceRateLimiter(
        sourceKey: 'https://b.com',
        concurrentRate: '500',
      );

      await a.withLimit(() async => 1);
      final sw = Stopwatch()..start();
      await b.withLimit(() async => 2);
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(100));
    });
  });

  group('SourceRateLimiter 窗口计数（次数/毫秒）', () {
    test('窗口内未超次数时不等待', () async {
      const limiter = SourceRateLimiter(
        sourceKey: 'https://a.com',
        concurrentRate: '5/1000',
      );

      final sw = Stopwatch()..start();
      for (var i = 0; i < 5; i++) {
        await limiter.withLimit(() async => i);
      }
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(200));
    });

    test('窗口内超出次数后需要等到下一个窗口', () async {
      const limiter = SourceRateLimiter(
        sourceKey: 'https://a.com',
        concurrentRate: '2/400',
      );

      final sw = Stopwatch()..start();
      // 第 1 次建记录，第 2、3 次落在窗口内，第 4 次开始超出
      for (var i = 0; i < 4; i++) {
        await limiter.withLimit(() async => i);
      }
      sw.stop();

      expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(380));
    });

    test('窗口计数模式允许并发，不串行化', () async {
      const limiter = SourceRateLimiter(
        sourceKey: 'https://a.com',
        concurrentRate: '10/1000',
      );

      final sw = Stopwatch()..start();
      await Future.wait([
        for (var i = 0; i < 5; i++)
          limiter.withLimit(() async {
            await Future<void>.delayed(const Duration(milliseconds: 100));
            return i;
          }),
      ]);
      sw.stop();

      // 串行会是 500ms 以上，并发应接近单次的 100ms
      expect(sw.elapsedMilliseconds, lessThan(300));
    });
  });
}

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/dio_helper.dart';

/// 记录每个请求实际到达（放行后进入网络栈）时刻的假适配器。
/// 不发任何真实网络请求。
class _RecordingAdapter implements HttpClientAdapter {
  final List<DateTime> arrivals = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    arrivals.add(DateTime.now());
    return ResponseBody.fromString('ok', 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  // 只验证行为关系：同主机相邻放行间隔 >= 最小间隔、首请求立即放行、
  // 跨主机互不阻塞。500ms 具体值通过语义断言间接覆盖，避免绑死常量。
  const minInterval = Duration(milliseconds: 500);
  // 计时抖动容差：Windows 测试环境的 Future.delayed 有几毫秒误差。
  const tolerance = Duration(milliseconds: 60);

  group('DioHelper 请求节流（按主机）', () {
    test('同一主机并发请求：首请求立即放行，其后逐个放行且间隔达标', () async {
      final dio = DioHelper.create();
      final adapter = _RecordingAdapter();
      dio.httpClientAdapter = adapter;

      // 同一瞬间发起 4 个同主机请求
      await Future.wait([
        dio.get('https://a.example.com/x'),
        dio.get('https://a.example.com/y'),
        dio.get('https://a.example.com/z'),
        dio.get('https://a.example.com/w'),
      ]);

      expect(adapter.arrivals, hasLength(4));
      final fromStart = adapter.arrivals
          .map((t) => t.difference(adapter.arrivals.first))
          .toList();
      // 首请求立即放行
      expect(fromStart.first, lessThan(const Duration(milliseconds: 100)));
      // 其后每个请求与前一个的间隔 >= 500ms（间隔逐个生效，不再集中放行）
      for (var i = 1; i < fromStart.length; i++) {
        final gap = fromStart[i] - fromStart[i - 1];
        expect(
          gap,
          greaterThanOrEqualTo(minInterval - tolerance),
          reason: '第 $i 个请求与前一请求的间隔 $gap 应 >= 500ms',
        );
      }
      dio.close(force: true);
    });

    test('跨主机独立性：A 主机节流期间 B 主机请求立即放行', () async {
      final dioA = DioHelper.create()..httpClientAdapter = _RecordingAdapter();
      final dioB = DioHelper.create()..httpClientAdapter = _RecordingAdapter();
      final adapterA = dioA.httpClientAdapter as _RecordingAdapter;
      final adapterB = dioB.httpClientAdapter as _RecordingAdapter;

      final stopwatch = Stopwatch()..start();
      // A 主机连发两个请求：第二个要等 500ms
      await dioA.get('https://a.example.com/1');
      final pendingSecondA = dioA.get('https://a.example.com/2');
      // B 主机的请求在 A 被节流期间发起
      await dioB.get('https://b.example.com/1');
      final bElapsed = stopwatch.elapsed;
      await pendingSecondA;

      // B 不应等满 500ms（A 的窗口不影响 B）
      expect(
        bElapsed,
        lessThan(minInterval),
        reason: 'B 主机请求在 A 主机节流期间应立即放行，实际等待 $bElapsed',
      );
      // A 的第二个请求确实被节流：间隔 >= 500ms
      final aArrivals = adapterA.arrivals;
      expect(aArrivals, hasLength(2));
      expect(
        aArrivals[1].difference(aArrivals[0]),
        greaterThanOrEqualTo(minInterval - tolerance),
      );
      expect(adapterB.arrivals, hasLength(1));

      dioA.close(force: true);
      dioB.close(force: true);
    });

    test('多主机交错请求全部按序完成', () async {
      final dio = DioHelper.create();
      final adapter = _RecordingAdapter();
      dio.httpClientAdapter = adapter;

      final futures = [
        dio.get('https://a.example.com/1'),
        dio.get('https://b.example.com/1'),
        dio.get('https://a.example.com/2'),
        dio.get('https://b.example.com/2'),
        dio.get('https://a.example.com/3'),
      ];
      await Future.wait(futures);

      expect(adapter.arrivals, hasLength(5));
      // 到达时间单调不减（各主机串行放行）
      for (var i = 1; i < adapter.arrivals.length; i++) {
        expect(
          adapter.arrivals[i].isBefore(adapter.arrivals[i - 1]),
          isFalse,
          reason: '到达时间应单调',
        );
      }
      dio.close(force: true);
    });
  });
}

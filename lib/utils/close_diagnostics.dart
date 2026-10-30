import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_version.dart';

/// Opt-in observation only. Never awaits business work or changes shutdown order.
/// Native envelopes provide the authoritative runId/closeId and QPC timestamp.
abstract final class CloseDiagnostics {
  static const preferenceKey = 'close_flow_diagnostics';
  static const channel = MethodChannel('legado/close_diagnostics');
  static bool enabled = false;
  static String? filePath;
  static String? runId;
  static String? closeId;
  static String? writerError;
  static int transportFailures = 0;
  static final _clock = Stopwatch()..start();
  static Timer? _heartbeat;
  static int _lastBeatUs = 0;
  static int _maxLagUs = 0;
  static int _lastLagEventUs = 0;
  static int _sequence = 0;
  static final Map<int, DiagnosticSpan> _active = {};

  static Future<void> initialize() async {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'nativeClose' && enabled) {
        closeId = (call.arguments as Map)['closeId'] as String?;
        event('native_close_delivered', fields: heartbeatSnapshot);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await _configure(prefs.getBool(preferenceKey) ?? false);
  }

  static Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(preferenceKey, value);
    await _configure(value);
  }

  static Future<void> _configure(bool value) async {
    _heartbeat?.cancel();
    _heartbeat = null;
    enabled = value;
    writerError = null;
    final beforeUs = _clock.elapsedMicroseconds;
    try {
      final response = await channel.invokeMapMethod<String, dynamic>(
        'configure',
        {'enabled': value, 'version': AppVersion.fullVersion},
      );
      filePath = response?['path'] as String?;
      runId = response?['runId'] as String?;
      writerError = response?['error'] as String?;
      if (value) {
        event(
          'clock_calibration',
          fields: {
            'dartBeforeUs': beforeUs,
            'dartAfterUs': _clock.elapsedMicroseconds,
            'nativeQpc': response?['qpc'],
            'qpcFrequency': response?['qpcFrequency'],
            'uncertaintyUs': _clock.elapsedMicroseconds - beforeUs,
          },
        );
      }
    } catch (error) {
      writerError = error.runtimeType.toString();
      transportFailures++;
      developer.log('close diagnostics bridge unavailable: $writerError');
    }
    if (value) {
      _lastBeatUs = _clock.elapsedMicroseconds;
      _maxLagUs = 0;
      _heartbeat = Timer.periodic(const Duration(milliseconds: 500), (_) {
        final now = _clock.elapsedMicroseconds;
        final lag = (now - _lastBeatUs - 500000).clamp(0, 1 << 62);
        _lastBeatUs = now;
        if (lag > _maxLagUs) _maxLagUs = lag;
        if (lag > 200000 && now - _lastLagEventUs > 5000000) {
          _lastLagEventUs = now;
          event('heartbeat_lag', fields: heartbeatSnapshot);
        }
      });
      event(
        'diagnostics_ready',
        fields: {
          'coverage': 'instrumented_tasks_only',
          'restartForFullSession': true,
        },
      );
    } else {
      _active.clear();
      closeId = null;
    }
  }

  static Map<String, Object?> get heartbeatSnapshot => {
    'heartbeatActive': _heartbeat?.isActive ?? false,
    'lastBeatUs': _lastBeatUs,
    'sinceBeatUs': _clock.elapsedMicroseconds - _lastBeatUs,
    'maxLagUs': _maxLagUs,
    'transportFailures': transportFailures,
  };

  static void closeRequested({required bool duplicate}) {
    event(
      'dart_close',
      result: duplicate ? 'duplicate_ignored' : 'first',
      fields: heartbeatSnapshot,
    );
    if (!duplicate) snapshot();
  }

  static void snapshot() {
    if (!enabled) return;
    event(
      'active_tasks',
      result: 'snapshot',
      fields: {
        'coverage': 'instrumented_tasks_only',
        'tasks': _active.values
            .map(
              (s) => {
                'taskId': s.id,
                'event': s.name,
                'elapsedUs': _clock.elapsedMicroseconds - s.startedUs,
                'timedOut': s.timedOut,
              },
            )
            .toList(),
        'unobservedTasks': 'unknown_not_zero',
      },
    );
  }

  static DiagnosticSpan start(
    String name, {
    Map<String, Object?> fields = const {},
  }) {
    final span = DiagnosticSpan._(
      name,
      enabled ? ++_sequence : 0,
      _clock.elapsedMicroseconds,
      enabled,
    );
    if (span.recording) {
      _active[span.id] = span;
      event(
        name,
        phase: 'begin',
        result: 'running',
        fields: {'taskId': span.id, ...fields},
      );
    }
    return span;
  }

  /// Observes a branch; returns the original Future, preserving its errors/order.
  static Future<T> observe<T>(String name, Future<T> future) {
    if (enabled) start(name).observe(future);
    return future;
  }

  static void event(
    String name, {
    String phase = 'instant',
    String result = 'observed',
    int elapsedUs = 0,
    Map<String, Object?> fields = const {},
  }) {
    if (!enabled) return;
    final payload = jsonEncode({
      'event': name,
      'phase': phase,
      'result': result,
      'elapsedUs': elapsedUs,
      'dartUs': _clock.elapsedMicroseconds,
      'dartCloseId': closeId,
      ...fields,
    });
    unawaited(
      channel.invokeMethod<void>('event', payload).catchError((Object error) {
        transportFailures++;
        writerError = error.runtimeType.toString();
        // Never recurse through the runtime logger or expose exception payloads.
        developer.log('close diagnostic transport failed: $writerError');
      }),
    );
  }

  static void disposeHeartbeat() {
    event('heartbeat_dispose', fields: heartbeatSnapshot);
    _heartbeat?.cancel();
    _heartbeat = null;
  }
}

class DiagnosticSpan {
  DiagnosticSpan._(this.name, this.id, this.startedUs, this.recording);
  final String name;
  final int id;
  final int startedUs;
  final bool recording;
  bool completed = false;
  bool timedOut = false;

  void observe<T>(Future<T> future) {
    if (!recording) return;
    unawaited(
      future.then<void>(
        (_) => finish(),
        onError: (Object e, StackTrace s) {
          finish(
            result: 'failed',
            fields: {'errorType': e.runtimeType.toString()},
          );
        },
      ),
    );
  }

  void waitTimedOut() {
    timedOut = true;
    if (!recording) return;
    CloseDiagnostics.event(
      name,
      phase: 'wait_end',
      result: 'timeout',
      elapsedUs: CloseDiagnostics._clock.elapsedMicroseconds - startedUs,
      fields: {
        'taskId': id,
        'originalStillRunning': !completed,
        'cancelled': false,
      },
    );
  }

  void finish({
    String result = 'completed_future',
    Map<String, Object?> fields = const {},
  }) {
    if (completed) return;
    completed = true;
    if (!recording) return;
    CloseDiagnostics._active.remove(id);
    CloseDiagnostics.event(
      name,
      phase: 'end',
      result: result,
      elapsedUs: CloseDiagnostics._clock.elapsedMicroseconds - startedUs,
      fields: {'taskId': id, 'afterTimeout': timedOut, ...fields},
    );
  }
}

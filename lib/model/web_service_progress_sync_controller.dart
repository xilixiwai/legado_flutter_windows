import 'dart:async';

import 'web_service_book_binding.dart';

enum WebServiceProgressSyncStatus { synced, syncing, failed }

/// Coalesces character-based Android progress without retaining a write backlog.
///
/// There is at most one physical [send] Future and one latest pending snapshot.
/// Page changes wait [debounce], capped by [maxWait] for a continuous burst;
/// chapter changes and [flush] make the pending snapshot immediately eligible.
/// [send] should use a bounded/cancellable transport such as the reader service.
/// A flush deadline only bounds the caller's wait: it never releases an ongoing
/// transport's serial slot, even if that transport ignores its own deadline.
class WebServiceProgressSyncController {
  WebServiceProgressSyncController({
    required this.send,
    this.debounce = const Duration(milliseconds: 600),
    this.maxWait = const Duration(seconds: 2),
    this.onChanged,
  }) {
    if (debounce <= Duration.zero || maxWait < debounce) {
      throw ArgumentError('Require 0 < debounce <= maxWait');
    }
  }

  final Future<bool> Function(WebServiceBookProgress progress) send;
  final Duration debounce;
  final Duration maxWait;
  final void Function()? onChanged;

  WebServiceProgressSyncStatus _status = WebServiceProgressSyncStatus.synced;
  WebServiceBookProgress? _latestProgress;
  WebServiceBookProgress? _lastAcknowledged;
  WebServiceBookProgress? _pendingProgress;
  _ProgressSend? _inFlight;
  Timer? _debounceTimer;
  Timer? _maxWaitTimer;
  final Set<_ProgressFlush> _flushes = {};
  bool _pendingReady = false;
  bool _automaticPaused = false;
  bool _disposed = false;

  WebServiceProgressSyncStatus get status => _status;
  WebServiceBookProgress? get latestProgress => _latestProgress;
  WebServiceBookProgress? get lastAcknowledged => _lastAcknowledged;
  WebServiceBookProgress? get pendingProgress => _pendingProgress;
  bool get isInFlight => _inFlight != null;

  bool get _isSynced =>
      _inFlight == null &&
      _pendingProgress == null &&
      _lastAcknowledged == _latestProgress;

  /// Records the latest already-mapped remote chapter/character position.
  ///
  /// The chapter number is the Android chapter entity's original index, not a
  /// filtered reader-list position. Reobserving an identical snapshot is a
  /// no-op, including after failure; [flush] is the explicit retry entry point.
  /// Calls after [dispose] are ignored, so late reader callbacks cannot send.
  void observe(WebServiceBookProgress progress, {bool chapterChanged = false}) {
    if (_disposed || progress == _latestProgress) return;
    final previous = _latestProgress;
    _latestProgress = progress;
    _automaticPaused = false;

    if (_inFlight == null && progress == _lastAcknowledged) {
      _pendingProgress = null;
      _pendingReady = false;
      _cancelTimers();
      _status = WebServiceProgressSyncStatus.synced;
      _completeFlushes(true);
      onChanged?.call();
      return;
    }

    _pendingProgress = progress;
    _status = WebServiceProgressSyncStatus.syncing;
    if (chapterChanged ||
        (previous != null && previous.chapterIndex != progress.chapterIndex) ||
        _flushes.isNotEmpty ||
        _pendingReady) {
      _makePendingReady();
    } else {
      _debounceTimer?.cancel();
      _debounceTimer = Timer(debounce, _makePendingReady);
      _maxWaitTimer ??= Timer(maxWait, _makePendingReady);
    }
    onChanged?.call();
  }

  /// Sends the latest snapshot and waits at most [timeout] for acknowledgement.
  ///
  /// Returns false on a negative response, exception, deadline, or disposal.
  /// Failure pauses automatic sends and retains only the latest position;
  /// a new distinct observation or an explicit flush can resume. No timer
  /// retries an old position. Call before disposing when leaving a reader.
  Future<bool> flush({required Duration timeout}) {
    if (timeout < Duration.zero) {
      throw ArgumentError.value(timeout, 'timeout', 'Must be nonnegative');
    }
    if (_disposed) return Future<bool>.value(false);
    if (_isSynced) return Future<bool>.value(true);

    final wait = _ProgressFlush();
    _flushes.add(wait);
    wait.timer = Timer(timeout, _onFlushTimeout);
    _automaticPaused = false;
    _status = WebServiceProgressSyncStatus.syncing;
    _makePendingReady();
    onChanged?.call();
    return wait.completer.future;
  }

  void _makePendingReady() {
    _cancelTimers();
    _pendingReady = _pendingProgress != null;
    _trySend();
  }

  void _trySend() {
    if (_disposed || _automaticPaused || _inFlight != null || !_pendingReady) {
      return;
    }
    final progress = _pendingProgress;
    if (progress == null) return;
    final operation = _ProgressSend(progress);
    _inFlight = operation;
    _pendingProgress = null;
    _pendingReady = false;
    _status = WebServiceProgressSyncStatus.syncing;
    // Set the serial slot before invoking user code, including a synchronous
    // exception or a reentrant observe from the sender.
    unawaited(
      Future<bool>.sync(() => send(progress)).then<void>(
        (success) => _completeSend(operation, success),
        onError: (Object error, StackTrace stackTrace) {
          _completeSend(operation, false);
        },
      ),
    );
  }

  void _completeSend(_ProgressSend operation, bool success) {
    if (!identical(_inFlight, operation)) return;
    _inFlight = null;
    if (_disposed) return;

    if (!success) {
      _pauseAfterFailure();
      return;
    }
    _lastAcknowledged = operation.progress;
    // A deadline may have retained the still-in-flight position. Its eventual
    // success confirms it; do not send the identical snapshot a second time.
    if (_pendingProgress == operation.progress) {
      _pendingProgress = null;
      _pendingReady = false;
      _cancelTimers();
    }
    if (_isSynced) {
      _automaticPaused = false;
      _status = WebServiceProgressSyncStatus.synced;
      _completeFlushes(true);
    } else if (!_automaticPaused) {
      _status = WebServiceProgressSyncStatus.syncing;
      _trySend();
    }
    // A late acknowledgement for an older position cannot turn a timed-out
    // latest snapshot into "synced" or restart the paused queue.
    onChanged?.call();
  }

  void _onFlushTimeout() {
    if (_disposed || _flushes.isEmpty) return;
    _pauseAfterFailure();
  }

  void _pauseAfterFailure() {
    _cancelTimers();
    _pendingProgress = _latestProgress;
    _pendingReady = false;
    _automaticPaused = true;
    _status = WebServiceProgressSyncStatus.failed;
    _completeFlushes(false);
    onChanged?.call();
  }

  void _completeFlushes(bool success) {
    final waits = _flushes.toList(growable: false);
    _flushes.clear();
    for (final wait in waits) {
      wait.timer?.cancel();
      wait.completer.complete(success);
    }
  }

  void _cancelTimers() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _maxWaitTimer?.cancel();
    _maxWaitTimer = null;
  }

  /// Stops scheduling and resolves flush callers; it does not pretend to cancel
  /// a transport Future. Its eventual completion cannot notify or send again.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cancelTimers();
    _completeFlushes(false);
  }
}

class _ProgressSend {
  const _ProgressSend(this.progress);

  final WebServiceBookProgress progress;
}

class _ProgressFlush {
  final Completer<bool> completer = Completer<bool>();
  Timer? timer;
}

import 'dart:async';

/// Execution priority for network requests.
enum RequestPriority {
  /// Visible primary screen data (e.g. active Home summary).
  critical(0),

  /// User-initiated refresh or active filter/period switch.
  high(1),

  /// Background stale-while-revalidate refresh for visible data.
  normal(2),

  /// Opportunistic prefetch or non-visible tab warm-up.
  low(3);

  const RequestPriority(this.rank);
  final int rank;
}

class _QueuedTask<T> {
  final String key;
  final Future<T> Function() task;
  final Completer<T> completer;
  RequestPriority priority;
  final int sequence;

  _QueuedTask({
    required this.key,
    required this.task,
    required this.completer,
    required this.priority,
    required this.sequence,
  });
}

/// Coordinates concurrent network requests with:
/// - In-flight & queued deduplication by [key]
/// - Priority scheduling ([RequestPriority])
/// - Configurable concurrency limit ([maxConcurrent])
class RequestCoordinator {
  final int maxConcurrent;

  final Map<String, Future<dynamic>> _inFlight = {};
  final Map<String, _QueuedTask<dynamic>> _queuedByKey = {};
  final List<_QueuedTask<dynamic>> _queue = [];
  int _activeCount = 0;
  int _sequenceCounter = 0;

  int _totalScheduled = 0;
  int _deduplicatedCount = 0;
  int _executedCount = 0;

  RequestCoordinator({this.maxConcurrent = 3})
    : assert(maxConcurrent > 0, 'maxConcurrent must be at least 1');

  int get inFlightCount => _activeCount;
  int get queuedCount => _queue.length;
  int get totalScheduled => _totalScheduled;
  int get deduplicatedCount => _deduplicatedCount;
  int get executedCount => _executedCount;

  /// Schedules [fetcher] under [key] with [priority].
  ///
  /// If an identical [key] is already in-flight or queued, returns its existing
  /// [Future] instead of issuing a duplicate request. If queued with lower
  /// priority, promotes the queued task to [priority].
  Future<T> schedule<T>({
    required String key,
    required Future<T> Function() fetcher,
    RequestPriority priority = RequestPriority.normal,
  }) {
    _totalScheduled++;

    final existingInFlight = _inFlight[key];
    if (existingInFlight != null) {
      _deduplicatedCount++;
      return existingInFlight.then((value) => value as T);
    }

    final existingQueued = _queuedByKey[key];
    if (existingQueued != null) {
      _deduplicatedCount++;
      if (priority.rank < existingQueued.priority.rank) {
        existingQueued.priority = priority;
        _sortQueue();
      }
      return existingQueued.completer.future.then((value) => value as T);
    }

    final completer = Completer<T>();
    final task = _QueuedTask<T>(
      key: key,
      task: fetcher,
      completer: completer,
      priority: priority,
      sequence: _sequenceCounter++,
    );

    _queuedByKey[key] = task;
    _queue.add(task);
    _sortQueue();
    _pump();

    return completer.future;
  }

  void _sortQueue() {
    _queue.sort((a, b) {
      final rankCmp = a.priority.rank.compareTo(b.priority.rank);
      if (rankCmp != 0) return rankCmp;
      return a.sequence.compareTo(b.sequence);
    });
  }

  void _pump() {
    while (_activeCount < maxConcurrent && _queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      _queuedByKey.remove(next.key);
      _activeCount++;
      _executedCount++;

      final future = Future<dynamic>(() => next.task());
      _inFlight[next.key] = future;

      future.then(
        (value) {
          _inFlight.remove(next.key);
          _activeCount--;
          if (!next.completer.isCompleted) {
            next.completer.complete(value);
          }
          _pump();
        },
        onError: (Object error, StackTrace stackTrace) {
          _inFlight.remove(next.key);
          _activeCount--;
          if (!next.completer.isCompleted) {
            next.completer.completeError(error, stackTrace);
          }
          _pump();
        },
      );
    }
  }

  void resetMetrics() {
    _totalScheduled = 0;
    _deduplicatedCount = 0;
    _executedCount = 0;
  }
}

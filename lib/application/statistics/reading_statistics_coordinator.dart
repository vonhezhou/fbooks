import 'package:fbooks/application/statistics/reading_timer.dart';

class ReadingStatisticsObserver {
  const ReadingStatisticsObserver({
    required this.onPosition,
    required this.onActivity,
    this.onUnavailable,
  });
  final void Function(ReadingStatisticsPosition) onPosition;
  final void Function() onActivity;
  final void Function()? onUnavailable;
}

class ReadingStatisticsCoordinator {
  final _observers = <String, Set<ReadingStatisticsObserver>>{};
  void Function() attach(
    String publicationId,
    ReadingStatisticsObserver observer,
  ) {
    (_observers[publicationId] ??= <ReadingStatisticsObserver>{}).add(observer);
    return () {
      _observers[publicationId]?.remove(observer);
      if (_observers[publicationId]?.isEmpty == true) {
        _observers.remove(publicationId);
      }
    };
  }

  void position(String publicationId, ReadingStatisticsPosition value) {
    for (final observer
        in _observers[publicationId]?.toList() ??
            <ReadingStatisticsObserver>[]) {
      observer.onPosition(value);
    }
  }

  void unavailable(String publicationId) {
    for (final observer
        in _observers[publicationId]?.toList() ??
            <ReadingStatisticsObserver>[]) {
      observer.onUnavailable?.call();
    }
  }

  void activity(String publicationId) {
    for (final observer
        in _observers[publicationId]?.toList() ??
            <ReadingStatisticsObserver>[]) {
      observer.onActivity();
    }
  }
}

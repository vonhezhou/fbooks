abstract interface class ReadingStatisticsClock {
  Duration get elapsed;
  DateTime get now;
}

class MonotonicReadingStatisticsClock implements ReadingStatisticsClock {
  final _watch = Stopwatch()..start();
  @override
  Duration get elapsed => _watch.elapsed;
  @override
  DateTime get now => DateTime.now();
}

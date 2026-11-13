import 'dart:async';

import 'package:fbooks/application/statistics/reading_statistics_clock.dart';
import 'package:fbooks/domain/statistics/reading_statistics.dart';

class MemoryReadingStatistics implements ReadingStatisticsRepository {
  final records = <String, ReadingSessionRecord>{};
  final _changes = StreamController<void>.broadcast(sync: true);
  int currentGeneration = 0;
  bool failSave = false;
  @override
  Future<int> generation() async => currentGeneration;
  @override
  Stream<int> watchGeneration() async* {
    yield currentGeneration;
    yield* _changes.stream.map((_) => currentGeneration).distinct();
  }

  @override
  Stream<List<ReadingSessionRecord>> watchSessions() async* {
    yield records.values.toList();
    yield* _changes.stream.map((_) => records.values.toList());
  }

  @override
  Future<bool> save(ReadingSessionRecord value) async {
    if (failSave) throw StateError('write failure');
    if (value.generation != currentGeneration) return false;
    records[value.id] = value;
    _changes.add(null);
    return true;
  }

  @override
  Future<void> clear() async {
    currentGeneration++;
    records.clear();
    _changes.add(null);
  }

  Future<void> close() => _changes.close();
}

class MemoryReadingStatisticsPreferences
    implements ReadingStatisticsPreferencesRepository {
  var value = const ReadingStatisticsPreferences();
  bool failLoad = false;
  bool failSave = false;
  @override
  Future<ReadingStatisticsPreferences> load() async {
    if (failLoad) throw StateError('read failure');
    return value;
  }

  @override
  Future<void> save(ReadingStatisticsPreferences next) async {
    if (failSave) throw StateError('write failure');
    value = next;
  }
}

class TestReadingStatisticsClock implements ReadingStatisticsClock {
  Duration time = Duration.zero;
  void advance(Duration duration) => time += duration;
  @override
  Duration get elapsed => time;
  @override
  DateTime get now => DateTime.utc(2026, 11, 13).add(time);
}

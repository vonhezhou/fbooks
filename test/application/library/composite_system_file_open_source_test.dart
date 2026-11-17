import 'dart:async';

import 'package:fbooks/application/library/system_file_open.dart';
import 'package:flutter_test/flutter_test.dart';

class _Source extends EmptySystemFileOpenSource {
  final events = StreamController<void>.broadcast(sync: true);
  final finished = <String, bool>{};
  List<SystemFileOpenRequest> pending = [];
  bool fail = false;
  int retries = 0;
  @override
  Stream<void> get changes => events.stream;
  @override
  Future<List<SystemFileOpenRequest>> takePending() async {
    if (fail) throw StateError('Source unavailable');
    final result = pending;
    pending = [];
    return result;
  }

  @override
  Future<void> finish(String id, {bool succeeded = true}) async {
    finished[id] = succeeded;
  }

  @override
  Future<void> retryPending() async {
    retries++;
    if (fail) throw StateError('Retry unavailable');
  }
}

void main() {
  late _Source system;
  late _Source wifi;
  late CompositeSystemFileOpenSource source;
  setUp(() {
    system = _Source();
    wifi = _Source();
    source = CompositeSystemFileOpenSource({'system': system, 'wifi': wifi});
  });
  tearDown(() async {
    await source.close();
    await system.events.close();
    await wifi.events.close();
  });
  SystemFileOpenRequest request({bool open = true}) => SystemFileOpenRequest(
    id: 'same:id',
    locations: [Uri.file('/tmp/book.txt')],
    persistent: true,
    openAfterImport: open,
  );
  test(
    'identical batch IDs retain source ownership and opening policy',
    () async {
      system.pending = [request()];
      wifi.pending = [request(open: false)];
      final pending = await source.takePending();
      expect(pending.map((r) => r.id), ['system:same:id', 'wifi:same:id']);
      expect(pending.first.openAfterImport, isTrue);
      expect(pending.last.openAfterImport, isFalse);
      await source.finish(pending.first.id);
      await source.finish(pending.last.id, succeeded: false);
      expect(system.finished, {'same:id': true});
      expect(wifi.finished, {'same:id': false});
    },
  );
  test(
    'one failing source preserves other pending imports and retries both',
    () async {
      system.fail = true;
      wifi.pending = [request(open: false)];
      expect(await source.takePending(), hasLength(1));
      await expectLater(source.retryPending(), throwsStateError);
      expect(wifi.retries, 1);
      expect(system.retries, 1);
      await expectLater(source.takePending(), throwsStateError);
    },
  );
  test(
    'both sources notify the host and close releases subscriptions',
    () async {
      var changes = 0;
      final subscription = source.changes.listen((_) {
        changes++;
      });
      system.events.add(null);
      wifi.events.add(null);
      expect(changes, 2);
      await subscription.cancel();
      await source.close();
      expect(system.events.hasListener, isFalse);
      expect(wifi.events.hasListener, isFalse);
    },
  );
}

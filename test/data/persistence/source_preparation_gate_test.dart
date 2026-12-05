import 'dart:async';

import 'package:fbooks/data/persistence/source_preparation_gate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('restore operations from different owners serialize across shared preparation', () async {
    final gate = SourcePreparationGate()..prepare = () async {};
    final entered = Completer<void>();
    final release = Completer<void>();
    var running = 0;
    var maximum = 0;
    final first = gate.duringRestore(() async {
      running++;
      maximum = running;
      entered.complete();
      await release.future;
      running--;
      return 1;
    });
    final second = gate.duringRestore(() async {
      running++;
      if (running > maximum) maximum = running;
      running--;
      return 2;
    });
    await entered.future;
    await Future<void>.delayed(Duration.zero);
    expect(running, 1);
    expect(maximum, 1);
    release.complete();
    expect(await Future.wait([first, second]), [1, 2]);
    expect(maximum, 1);
  });
}

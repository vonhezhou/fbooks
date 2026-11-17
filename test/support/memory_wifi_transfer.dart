import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/application/library/wifi_transfer.dart';

final memoryWifiTransferOverride = wifiTransferProvider.overrideWith((ref) {
  final transfer = MemoryWifiTransfer();
  ref.onDispose(() => unawaited(transfer.close()));
  return transfer;
});

class MemoryWifiTransfer extends EmptySystemFileOpenSource
    implements WifiTransfer {
  final _states = StreamController<WifiTransferState>.broadcast(sync: true);
  WifiTransferState current = const WifiTransferState();
  int stops = 0;
  bool fail = false;
  @override
  WifiTransferState get state => current;
  @override
  Stream<WifiTransferState> get states => _states.stream;
  @override
  Future<List<WifiTransferAddress>> addresses() async => const [
    WifiTransferAddress(address: '192.168.1.2', name: 'Wi-Fi'),
  ];
  @override
  Future<void> start(WifiTransferAddress address) async {
    if (fail) throw StateError('Network unavailable');
    current = WifiTransferState(
      url: Uri.parse('http://${address.address}:8080'),
      code: '12345678',
    );
    _states.add(current);
  }

  @override
  Future<void> stop() async {
    stops++;
    current = const WifiTransferState();
    _states.add(current);
  }

  @override
  Future<void> close() => _states.close();
}

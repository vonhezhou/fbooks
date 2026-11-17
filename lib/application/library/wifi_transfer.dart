import 'package:fbooks/application/library/system_file_open.dart';

class WifiTransferAddress {
  const WifiTransferAddress({required this.address, required this.name});
  final String address;
  final String name;
}

class WifiTransferState {
  const WifiTransferState({
    this.url,
    this.code,
    this.fileName,
    this.receivedBytes = 0,
    this.totalBytes,
    this.pendingCount = 0,
    this.error,
  });
  final Uri? url;
  final String? code;
  final String? fileName;
  final int receivedBytes;
  final int? totalBytes;
  final int pendingCount;
  final Object? error;
  bool get running => url != null;
}

abstract interface class WifiTransfer implements SystemFileOpenSource {
  WifiTransferState get state;
  Stream<WifiTransferState> get states;
  Future<List<WifiTransferAddress>> addresses();
  Future<void> start(WifiTransferAddress address);
  Future<void> stop();
  Future<void> close();
}

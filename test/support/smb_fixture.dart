import 'dart:io';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/smb/smb_source.dart';

class FixtureShare implements SmbClient {
  List<int> payload = [1, 2, 3];
  int reads = 0;
  String? destination;
  Object? failure;
  Future<void> Function()? afterWrite;

  @override
  Future<List<SmbEntry>> list(
    Uri endpoint,
    SmbLogin login,
    List<String> directory,
    MansouImportCancellation cancellation,
  ) async {
    if (failure case final error?) throw error;
    return directory.isEmpty
        ? [
            SmbEntry(['中文目录']),
          ]
        : [
            SmbEntry([...directory, 'Book.txt'], size: 3),
          ];
  }

  @override
  Future<void> download(
    Uri endpoint,
    SmbLogin login,
    SmbEntry entry,
    String destination,
    MansouImportCancellation cancellation,
    void Function(int) progress,
  ) async {
    reads++;
    this.destination = destination;
    await File(destination).writeAsBytes(payload);
    progress(payload.length);
    await afterWrite?.call();
    if (failure case final error?) throw error;
  }
}

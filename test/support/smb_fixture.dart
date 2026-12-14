import 'dart:io';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';

class FixtureShare implements RemoteFileClient {
  List<int> payload = [1, 2, 3];
  int reads = 0;
  String? destination;
  Object? failure;
  Future<void> Function()? afterWrite;

  @override
  Future<List<RemoteFileEntry>> list(
    Uri endpoint,
    RemoteFileLogin login,
    List<String> directory,
    MansouImportCancellation cancellation,
  ) async {
    if (failure case final error?) throw error;
    return directory.isEmpty
        ? [
            RemoteFileEntry(['中文目录']),
          ]
        : [
            RemoteFileEntry([...directory, 'Book.txt'], size: 3),
          ];
  }

  @override
  Future<void> download(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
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

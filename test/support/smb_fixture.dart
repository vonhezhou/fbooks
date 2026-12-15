import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';

class FixtureShare implements PersistentRangeClient {
  int connections = 0, disconnections = 0;
  Future<void> Function()? connecting;
  @override
  Future<RemoteRangeConnection> connectRanges(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
  ) async {
    connections++;
    await connecting?.call();
    return (
      read: (offset, length, token) =>
          readRange(endpoint, login, entry, offset, length, token),
      close: () async {
        disconnections++;
      },
    );
  }

  RemoteFileEntry? comic;
  int rangeBytes = 0;
  @override
  Future<Uint8List> readRange(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    int offset,
    int length,
    MansouImportCancellation cancellation,
  ) async {
    if (failure case final error?) throw error;
    rangeBytes += length;
    return Uint8List.fromList(payload.sublist(offset, offset + length));
  }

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
            ?comic,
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

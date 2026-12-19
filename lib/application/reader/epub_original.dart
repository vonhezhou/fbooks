import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/reading/flow_link.dart';

typedef OriginalResource = ({String mimeType, Uint8List bytes});

/// 一次原版阅读只授权一个已核对来源的章节，关闭后不再响应资源请求。
abstract interface class EpubOriginal {
  Uri get location;
  bool get fixed;
  Future<OriginalResource?> read(Uri url);
  FlowLinkTarget? linkAt(int id);
  Future<void> close();
}

typedef OpenEpubOriginal = Future<EpubOriginal> Function(
  FlowReadingSession session,
  int chapter,
  bool Function() cancelled,
);

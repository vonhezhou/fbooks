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

/// 图片编号仅对已加载的单章有效，页面不能指定预览路径。
abstract interface class EpubChapterImages {
  int get imageCount;
  Future<OriginalResource?> readImage(int index);
}

/// 媒体编号只在当前章有效，不经 WebView 的 URL 资源接口读取。
typedef EpubMediaItem = ({String label, bool video, bool available});

abstract interface class EpubChapterMedia {
  List<EpubMediaItem> get media;
  Future<OriginalResource?> readMedia(int index);
}

typedef OpenEpubOriginal = Future<EpubOriginal> Function(
  FlowReadingSession session,
  int chapter,
  bool Function() cancelled,
);

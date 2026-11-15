import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/shared_publication_identity.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/domain/publication/publication.dart';

class FileSharedPublicationIdentity implements SharedPublicationIdentity {
  const FileSharedPublicationIdentity();

  @override
  Future<Uri?> identify(Uri location) async {
    final format = PublicationFormatDetector.fromFileName(location.path);
    // 文档文件夹的身份还包含图片、CSS 与链接章节，单个入口文件无法代表整包。
    if (format == null ||
        format == PublicationFormat.markdown ||
        format == PublicationFormat.html) {
      return null;
    }
    final digest = await sha256.bind(File.fromUri(location).openRead()).first;
    return Uri(
      scheme: 'fbooks-shared',
      host: 'sha256',
      path: '/${format.name}/$digest',
    );
  }
}

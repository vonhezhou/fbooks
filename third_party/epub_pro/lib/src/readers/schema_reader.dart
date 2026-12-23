import 'dart:async';

import 'package:archive/archive.dart';

import '../entities/epub_schema.dart';
import '../schema/navigation/epub_navigation.dart';
import '../utils/zip_path_utils.dart';
import 'navigation_reader.dart';
import 'package_reader.dart';
import 'root_file_path_reader.dart';

class SchemaReader {
  static Future<EpubSchema> readSchema(
    Archive epubArchive, {
    bool allowSpineFallback = false,
  }) async {
    final rootFilePath =
        (await RootFilePathReader.getRootFilePath(epubArchive))!;
    final contentDirectoryPath = ZipPathUtils.getDirectoryPath(rootFilePath);

    final package = await PackageReader.readPackage(epubArchive, rootFilePath);

    // 只允许目录读取失败时按 spine 阅读，容器和 OPF 的错误仍交给调用方。
    EpubNavigation? navigation;
    try {
      navigation = await NavigationReader.readNavigation(
        epubArchive,
        contentDirectoryPath,
        package,
      );
    } on Exception {
      if (!allowSpineFallback) rethrow;
    }

    return EpubSchema(
      package: package,
      navigation: navigation,
      contentDirectoryPath: contentDirectoryPath,
    );
  }
}

import 'package:path/path.dart' as path;

// 原生探针会使用正式偏好仓储，必须先阻止其在产品 bundle 中运行。
String isolatedEpubProbePath(String support, String name) {
  const applications = {
    'com.github.vonhezhou.fbooks.flowConversionAcceptance',
    'com.github.vonhezhou.fbooks.flow_conversion_acceptance',
  };
  if (!path.split(path.normalize(support)).any(applications.contains)) {
    throw StateError('Use a dedicated EPUB acceptance application');
  }
  if (name == '.' ||
      name == '..' ||
      path.isAbsolute(name) ||
      path.basename(name) != name) {
    throw ArgumentError.value(name, 'name', 'Expected a probe directory name');
  }
  return path.join(support, name);
}

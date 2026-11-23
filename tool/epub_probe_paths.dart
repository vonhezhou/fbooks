import 'package:path/path.dart' as path;

// 原生探针会使用正式偏好仓储，必须先阻止其在产品 bundle 中运行。
String isolatedEpubProbePath(
  String support,
  String name, {
  String? bundleIdentifier,
}) {
  const applications = {
    'com.github.vonhezhou.fbooks.flowConversionAcceptance',
    'com.github.vonhezhou.fbooks.flow_conversion_acceptance',
  };
  // iOS 容器路径只有 UUID，身份必须来自原生 Bundle.main，不能用编译参数自报。
  final isolated = bundleIdentifier == null
      ? path.split(path.normalize(support)).any(applications.contains)
      : applications.contains(bundleIdentifier);
  if (!isolated) {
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

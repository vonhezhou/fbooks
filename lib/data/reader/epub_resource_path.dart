import 'package:path/path.dart' as path;

String? resolveEpubPath(String? sourceFileName, String? value) {
  if (sourceFileName == null || value == null || value.isEmpty) {
    return null;
  }
  final uri = Uri.tryParse(value);
  if (uri == null || uri.hasScheme || uri.hasAuthority) {
    return null;
  }
  if (uri.path.isEmpty) return normalizeEpubPath(sourceFileName);
  final target = Uri.decodeComponent(uri.path);
  return normalizeEpubPath(
    path.posix.join(path.posix.dirname(sourceFileName), target),
  );
}

String normalizeEpubPath(String value) => path.posix.normalize(value);

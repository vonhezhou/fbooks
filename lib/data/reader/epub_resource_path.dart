import 'package:path/path.dart' as path;

String? resolveEpubPath(String? sourceFileName, String? value) {
  if (sourceFileName == null || value == null || value.isEmpty) {
    return null;
  }
  final uri = Uri.tryParse(value);
  if (uri == null || uri.hasScheme || uri.hasAuthority) {
    return null;
  }
  try {
    final target = uri.path.isEmpty
        ? normalizeEpubPath(sourceFileName)
        : normalizeEpubPath(
            path.posix.join(
              path.posix.dirname(sourceFileName),
              Uri.decodeComponent(uri.path),
            ),
          );
    return path.posix.isAbsolute(target) ||
            target == '..' ||
            target.startsWith('../')
        ? null
        : target;
  } on FormatException {
    return null;
  }
}

String normalizeEpubPath(String value) => path.posix.normalize(value);

/// The origin of a publication in the user's library.
///
/// A [LibrarySource] describes where the publication was discovered. It does
/// not describe how it is stored locally; that is an infrastructure concern.
enum LibrarySourceKind {
  local,
  opds,
  mansou,
  audiobookshelf,
  kavita,
  plugin,
  smb,
  webdav;

  bool get isFileSource => this == smb || this == webdav;
}

class LibrarySource {
  const LibrarySource({
    required this.id,
    required this.kind,
    required this.name,
    this.endpoint,
    this.pluginManifest,
  });

  final String id;
  final LibrarySourceKind kind;
  final String name;
  final Uri? endpoint;

  /// 已安装的声明式插件定义；凭据单独保存在安全存储。
  final String? pluginManifest;
}

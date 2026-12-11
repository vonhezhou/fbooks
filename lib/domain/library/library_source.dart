/// The origin of a publication in the user's library.
///
/// A [LibrarySource] describes where the publication was discovered. It does
/// not describe how it is stored locally; that is an infrastructure concern.
enum LibrarySourceKind { local, opds, mansou, audiobookshelf, kavita }

class LibrarySource {
  const LibrarySource({
    required this.id,
    required this.kind,
    required this.name,
    this.endpoint,
  });

  final String id;
  final LibrarySourceKind kind;
  final String name;
  final Uri? endpoint;
}

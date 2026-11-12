class ReaderFont {
  const ReaderFont({
    required this.id,
    required this.name,
    required this.family,
    this.available = true,
  });

  final String id;
  final String name;
  final String? family;
  final bool available;
}

abstract interface class ReaderFontRepository {
  Future<List<ReaderFont>> load();
  Future<ReaderFont?> pickAndImport();
}

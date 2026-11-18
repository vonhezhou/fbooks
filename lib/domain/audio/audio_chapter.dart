class AudioChapter {
  const AudioChapter({required this.title, required this.start});
  final String title;
  final Duration start;
}

abstract interface class AudioChapterReader {
  Future<List<AudioChapter>> read(Uri file);
}

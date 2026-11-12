enum PageCurlRenderer { mesh, shader }

class ReaderDisplayPreferences {
  const ReaderDisplayPreferences({
    this.showTimeInFullscreen = false,
    this.pageCurlRenderer = PageCurlRenderer.mesh,
  });

  final bool showTimeInFullscreen;
  final PageCurlRenderer pageCurlRenderer;

  ReaderDisplayPreferences copyWith({
    bool? showTimeInFullscreen,
    PageCurlRenderer? pageCurlRenderer,
  }) => ReaderDisplayPreferences(
    showTimeInFullscreen: showTimeInFullscreen ?? this.showTimeInFullscreen,
    pageCurlRenderer: pageCurlRenderer ?? this.pageCurlRenderer,
  );
}

abstract interface class ReaderDisplayPreferencesRepository {
  Future<ReaderDisplayPreferences> load();
  Future<void> save(ReaderDisplayPreferences preferences);
}

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get epubSyncTitle => 'Sync progress and bookmarks via WebDAV';

  @override
  String get textSyncTitle => 'Sync progress, bookmarks and highlights';

  @override
  String get highlightPrivacy =>
      'Highlights share only ranges and colors. Quotes come from this copy of the book. Notes stay on this device.';

  @override
  String get compareHighlights => 'Compare highlights';

  @override
  String get highlightSyncInfo =>
      'Merging restores highlights that still exist on the other side. Deletions do not sync.';

  @override
  String highlightConflicts(int count) {
    return 'Colors differ in $count ranges. Choose which colors to use for all of them.';
  }

  @override
  String get mergeLocalColors => 'Merge using local colors';

  @override
  String get mergeRemoteColors => 'Merge using remote colors';

  @override
  String get mergeHighlights => 'Merge highlights';

  @override
  String get highlightsEqual => 'Highlights match';

  @override
  String get highlightsDone => 'Highlights merged';

  @override
  String get highlightsChanged =>
      'The book or highlights changed. Compare again.';

  @override
  String get highlightsFailed =>
      'Could not confirm the merge. Compare highlights again.';

  @override
  String get highlightsInvalid =>
      'Could not verify highlights. Check the book version, ranges and duplicate colors for the same range.';

  @override
  String syncBookmarkName(int chapter, int offset) {
    return 'Chapter $chapter · Offset $offset';
  }

  @override
  String get syncCompareBookmarks => 'Compare bookmarks';

  @override
  String get syncMergeBookmarks => 'Merge bookmarks';

  @override
  String get syncBookmarksInfo =>
      'Only positions are shared. Names stay on this device. Deletions do not sync, so positions on the other device may reappear.';

  @override
  String syncBookmarksCounts(int download, int upload) {
    return 'Add $download positions on this device and $upload on the server.';
  }

  @override
  String get syncBookmarksEqual => 'Bookmark positions match';

  @override
  String get syncBookmarksDone => 'Bookmarks merged';

  @override
  String get syncBookmarksFailed =>
      'Bookmark merge unconfirmed. Compare again.';

  @override
  String get autoProgress => 'Automatically sync progress for this book';

  @override
  String get autoProgressInfo =>
      'Apply remote progress on open and upload on close when there is no conflict. Bookmarks and highlights stay manual. Replacing or forgetting the connection disables automatic sync for all books.';

  @override
  String get autoProgressChecking => 'Checking WebDAV progress…';

  @override
  String get autoProgressSkip => 'Read locally this time';

  @override
  String get autoProgressOffline =>
      'Progress sync failed. Using the local position.';

  @override
  String get autoProgressFailed =>
      'Progress was not uploaded. Compare manually in book details.';

  @override
  String get autoProgressChanged =>
      'Remote progress changed. Compare manually in book details.';

  @override
  String get epubSyncInfo =>
      'Use a separate HTTPS folder. Manual comparison only reads the selected remote record. Confirm to sync. Book fingerprints identify matching files. Bookmark names stay local. You can save one connection in secure storage after comparing.';

  @override
  String get epubSyncSave => 'Save connection on this device';

  @override
  String get epubSyncReplace => 'Replace saved connection';

  @override
  String get epubSyncForget => 'Forget saved connection';

  @override
  String get epubSyncSaved => 'Connection saved on this device';

  @override
  String get epubSyncStorageError =>
      'Could not access the saved connection. You can still enter the details manually.';

  @override
  String get epubSyncRoot => 'Sync folder URL';

  @override
  String get epubSyncCompare => 'Compare positions';

  @override
  String get epubSyncConflict =>
      'Both positions differ. Choose which one to keep.';

  @override
  String get epubSyncUpload => 'Keep local and upload';

  @override
  String get epubSyncDownload => 'Use remote on this device';

  @override
  String get epubSyncEqual => 'Positions match';

  @override
  String get epubSyncDone => 'Progress synced';

  @override
  String get epubSyncLocal => 'On this device';

  @override
  String get epubSyncRemote => 'On WebDAV';

  @override
  String get epubSyncNone => 'No saved position';

  @override
  String epubSyncPosition(int chapter, int percent, int start) {
    return 'Chapter $chapter · $percent% into chapter · offset $start';
  }

  @override
  String get epubSyncDir =>
      'Enter a separate HTTPS folder outside your WebDAV file sources.';

  @override
  String get epubSyncAuth =>
      'Check the account, password and folder permissions.';

  @override
  String get epubSyncBusy =>
      'Close the reader or wait for the current sync to finish.';

  @override
  String get epubSyncChanged =>
      'The book or position changed. Compare again before continuing.';

  @override
  String get epubSyncMissing =>
      'No remote position found. Check the folder or read the book first.';

  @override
  String get epubSyncInvalid =>
      'Could not verify the book version, position or ETag. Sync stopped.';

  @override
  String get epubSyncSecureConnection =>
      'Could not establish a secure connection. Check the server address, certificate and device clock.';

  @override
  String get epubSyncCorrupt =>
      'The local sync record is damaged. Compare again to rebuild it if both positions match. Otherwise, choose which position to keep.';

  @override
  String get epubSyncRecover => 'Compare again and recover';

  @override
  String get epubSyncBaseline =>
      'Could not access the local sync record. Check device storage and compare progress again.';

  @override
  String get epubSyncNetwork =>
      'The connection failed or timed out. Check your network and compare progress again.';

  @override
  String get epubSyncFailed =>
      'Could not confirm sync. Check the WebDAV service and compare progress again.';

  @override
  String get readerCompatibilityLayout => 'Compatibility layout';

  @override
  String get readerCompatibilityConversion =>
      'This book could not be prepared for the new layout. Your original file and reading records are retained. It will be checked again the next time you open it.';

  @override
  String get readerCompatibilityContent =>
      'The new layout could not preserve all chapter and link positions. This book keeps its compatible layout and reading records. It will be checked again the next time you open it.';

  @override
  String get readerCompatibilityRecords =>
      'Some saved reading positions could not be verified. This book keeps its compatible layout and reading records. It will be checked again the next time you open it.';

  @override
  String get readerCompatibilityAudio =>
      'Synchronized audio positions could not be verified for the new layout. This book keeps its compatible layout and audio. It will be checked again the next time you open it.';

  @override
  String get readerCurlRenderer => 'Paper curl renderer';

  @override
  String get openingFiles => 'Opening files…';

  @override
  String get dropPublications =>
      'Drop book files or a document folder to import';

  @override
  String get importDocumentFolder => 'Import document folder';

  @override
  String get appTitle => 'fBooks';

  @override
  String get library => 'Library';

  @override
  String get collections => 'Collections';

  @override
  String get collapseSidebar => 'Collapse sidebar';

  @override
  String get expandSidebar => 'Expand sidebar';

  @override
  String get searchPlugins => 'Search plugins';

  @override
  String get noPluginsFound => 'No plugins found';

  @override
  String get plugins => 'Plugins';

  @override
  String get settings => 'Settings';

  @override
  String get system => 'System';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get close => 'Close';

  @override
  String get minimizeWindow => 'Minimize window';

  @override
  String get maximizeWindow => 'Maximize window';

  @override
  String get restoreWindow => 'Restore window';

  @override
  String get closeWindow => 'Close window';

  @override
  String get retry => 'Retry';

  @override
  String get remove => 'Remove';

  @override
  String get add => 'Add';

  @override
  String get back => 'Back';

  @override
  String get next => 'Next';

  @override
  String get previous => 'Previous';

  @override
  String get done => 'Done';

  @override
  String get noItems => 'No items yet';

  @override
  String unableToLoad(String error) {
    return 'Unable to load: $error';
  }

  @override
  String booksCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
      zero: 'No books',
    );
    return '$_temp0';
  }

  @override
  String collectionsCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count custom collections',
      one: '1 custom collection',
      zero: 'No custom collections',
    );
    return '$_temp0';
  }

  @override
  String get language => 'Language';

  @override
  String get languageDescription =>
      'Follow your device language or choose an app language.';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageChineseSimplified => 'Chinese (Simplified)';

  @override
  String get appearance => 'Appearance';

  @override
  String get colorMode => 'Color mode';

  @override
  String get colorModeDescription =>
      'Follow the system or choose a permanent reading environment.';

  @override
  String get about => 'About';

  @override
  String get reading => 'Reading';

  @override
  String get localLibrary => 'Local library';

  @override
  String get comicReadingMode => 'Comic reading mode';

  @override
  String get comicReadingModeDescription =>
      'Choose direction and page spread from the comic reader toolbar.';

  @override
  String get appDescription => 'A local-first reader for comics and ebooks.';

  @override
  String get version => 'Version';

  @override
  String get newCollection => 'New collection';

  @override
  String get yourLists => 'Your lists';

  @override
  String createdCollections(int count) {
    return 'Created collections $count';
  }

  @override
  String get collectionActions => 'Collection actions';

  @override
  String get addBooks => 'Add books';

  @override
  String get editCollection => 'Edit collection';

  @override
  String get deleteCollection => 'Delete collection';

  @override
  String get collectionName => 'Collection name';

  @override
  String get collectionNameHint => 'Give this collection a name';

  @override
  String get collectionDescription => 'Description';

  @override
  String get collectionDescriptionHint =>
      'Optional details about this collection';

  @override
  String get createCollection => 'Create collection';

  @override
  String get saveCollection => 'Save collection';

  @override
  String get emptyCollectionsTitle => 'Create your first collection';

  @override
  String get emptyCollectionsDescription =>
      'Group books you want to keep together.';

  @override
  String get emptyCollectionTitle => 'This collection is empty';

  @override
  String get emptyCollectionDescription =>
      'Add books from your library to start reading.';

  @override
  String get startReading => 'Start reading';

  @override
  String get manageBooks => 'Manage books';

  @override
  String get removeBookFromCollection => 'Remove from collection';

  @override
  String get addBookToCollection => 'Add to collection';

  @override
  String get libraryEmptyTitle => 'Your library is empty';

  @override
  String get libraryEmptyDescription =>
      'Import CBZ, EPUB, PDF, TXT, MOBI/KF8, FB2, MP3, M4A or M4B files to start reading or listening.';

  @override
  String get importBooks => 'Import books';

  @override
  String get importingBooks => 'Importing…';

  @override
  String get searchBooks => 'Search books';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get allSources => 'All sources';

  @override
  String get localSource => 'Local';

  @override
  String get opdsSource => 'OPDS';

  @override
  String get allFormats => 'All formats';

  @override
  String get allPublications => 'All';

  @override
  String get ebookFormat => 'Ebooks';

  @override
  String get enterFullScreen => 'Enter full screen';

  @override
  String get exitFullScreen => 'Exit full screen';

  @override
  String get comicFormat => 'Comic';

  @override
  String get epubFormat => 'EPUB';

  @override
  String get textFormat => 'Text';

  @override
  String get sortByTitleAscending => 'Title: A–Z';

  @override
  String get sortByTitleDescending => 'Title: Z–A';

  @override
  String get noMatchingBooks => 'No matching books';

  @override
  String get noMatchingBooksDescription =>
      'Try changing the search or filters.';

  @override
  String get libraryActions => 'Library actions';

  @override
  String get openDetails => 'Open details';

  @override
  String get removeFromLibrary => 'Remove from library';

  @override
  String get openReader => 'Open reader';

  @override
  String lastRead(String value) {
    return 'Last read $value';
  }

  @override
  String get notReadYet => 'Not read yet';

  @override
  String get unknownRoute => 'This page does not exist.';

  @override
  String get backToLibrary => 'Back to library';

  @override
  String get opdsRetryCatalog => 'Retry catalog';

  @override
  String get opdsCatalogActions => 'Catalog actions';

  @override
  String get editCatalog => 'Edit catalog';

  @override
  String get removeCatalog => 'Remove catalog';

  @override
  String get browse => 'Browse';

  @override
  String get editOpdsCatalog => 'Edit OPDS catalog';

  @override
  String get catalogName => 'Catalog name';

  @override
  String get catalogUrl => 'Catalog URL';

  @override
  String get username => 'Username';

  @override
  String get password => 'Password';

  @override
  String get validCatalogCredentialsRequired =>
      'Enter a valid URL and both credentials.';

  @override
  String get removeCatalogTitle => 'Remove catalog?';

  @override
  String removeCatalogDescription(String name) {
    return 'Remove $name from this device? Its downloaded publications remain in your library.';
  }

  @override
  String get catalogHasPublications =>
      'Remove this catalog’s downloaded publications first.';

  @override
  String get cancelDownload => 'Cancel download';

  @override
  String get downloadToLibrary => 'Download to library or refresh metadata';

  @override
  String publicationAddedToLibrary(String title) {
    return '$title added to the library.';
  }

  @override
  String get downloadCancelled => 'Download cancelled.';

  @override
  String unableToDownloadPublication(String error) {
    return 'Unable to download publication: $error';
  }

  @override
  String get readingSettings => 'Reading settings';

  @override
  String get closeSettings => 'Close settings';

  @override
  String get previousPage => 'Previous page';

  @override
  String get nextPage => 'Next page';

  @override
  String pageProgress(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String get readingMode => 'Reading mode';

  @override
  String get textPagedMode => 'Horizontal pages';

  @override
  String get textScrollMode => 'Continuous scroll';

  @override
  String get doublePageSpread => 'Double-page spread';

  @override
  String get doublePageSpreadDescription =>
      'Show two pages at a time in horizontal modes.';

  @override
  String get readerEmptyTitle => 'Nothing to read';

  @override
  String get readerEmptyDescription =>
      'This publication has no readable content.';

  @override
  String get unableToOpenComic => 'Unable to open this comic';

  @override
  String unableToOpenPublication(String error) {
    return 'Unable to open this publication.\n$error';
  }

  @override
  String get tableOfContents => 'Table of contents';

  @override
  String get closeTableOfContents => 'Close table of contents';

  @override
  String get previousChapter => 'Previous chapter';

  @override
  String get nextChapter => 'Next chapter';

  @override
  String chapterProgress(int current, int total) {
    return 'Chapter $current of $total';
  }

  @override
  String unableToLoadChapter(String error) {
    return 'Unable to load this chapter.\n$error';
  }

  @override
  String get textSize => 'Text size';

  @override
  String get lineHeight => 'Line height';

  @override
  String get pageMargins => 'Page margins';

  @override
  String get readerAppearance => 'Appearance';

  @override
  String get sepia => 'Sepia';

  @override
  String get pluginTitle => 'Built-in integrations';

  @override
  String get pluginDescription =>
      'Fbooks keeps its reading sources local-first and built in.';

  @override
  String get opdsPluginTitle => 'OPDS catalogs';

  @override
  String get opdsPluginDescription =>
      'Browse compatible catalogs and download readable publications.';

  @override
  String get localFilesPluginTitle => 'Local files';

  @override
  String get localFilesPluginDescription =>
      'Import and read files stored on this device.';

  @override
  String get notFoundTitle => 'This page is not in your library.';

  @override
  String get notFoundDescription =>
      'Return to your library and choose a book to continue.';

  @override
  String notFoundRouteDescription(String routeName) {
    return '“$routeName” is not available. Return to your library and choose a book to continue.';
  }

  @override
  String get enabled => 'Enabled';

  @override
  String get notAvailable => 'Not available';

  @override
  String get pluginsDescription =>
      'Manage local imports and your configured OPDS catalogs.';

  @override
  String get localFilesDescription =>
      'Import local CBZ, EPUB, PDF, TXT, MOBI/KF8, FB2, MP3, M4A and M4B files, or choose a Markdown/HTML folder and its entry document.';

  @override
  String localLibraryBookCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books in your local library',
      one: '1 book in your local library',
      zero: 'No books in your local library',
    );
    return '$_temp0';
  }

  @override
  String get opdsCatalogues => 'OPDS catalogues';

  @override
  String get opdsCataloguesDescription =>
      'Browse OPDS 1 and OPDS 2 catalogues and add readable titles to the library.';

  @override
  String get configureCatalogues =>
      'Configure catalogues from the Library toolbar';

  @override
  String get thirdPartyExtensions => 'Third-party extensions';

  @override
  String get thirdPartyExtensionsDescription =>
      'No external extensions are installed. fBooks does not load unreviewed reader code.';

  @override
  String get thirdPartyExtensionsDetail =>
      'A plug-in API is deliberately outside the current local-first milestone';

  @override
  String get localPdfRequired => 'A local PDF file is required.';

  @override
  String get pdfFileMissing => 'The imported PDF file is missing.';

  @override
  String unableToLoadOpdsCatalog(String error) {
    return 'Unable to load the OPDS catalog.\\n$error';
  }

  @override
  String get noAuthorMetadata => 'No author metadata';

  @override
  String get usernameOptional => 'Username (optional)';

  @override
  String get passwordOptional => 'Password (optional)';

  @override
  String unableToLoadLibrary(String error) {
    return 'Unable to load the library: $error';
  }

  @override
  String get addLocalPublications => 'Add local publications';

  @override
  String get connectOpdsCatalog => 'Connect OPDS catalog';

  @override
  String get browseOpdsCatalogs => 'Browse OPDS catalogs';

  @override
  String get connect => 'Connect';

  @override
  String get validHttpCatalogUrlRequired =>
      'Enter a valid HTTP(S) catalog URL.';

  @override
  String get usernameAndPasswordRequired =>
      'Enter both a username and password.';

  @override
  String get noOpdsCatalogs => 'No OPDS catalogs connected yet.';

  @override
  String get opdsCatalogs => 'OPDS catalogs';

  @override
  String get yourLibrary => 'Your library';

  @override
  String get libraryWelcome => 'Your library will appear here.';

  @override
  String get libraryWelcomeDescription =>
      'Start by importing a local publication or connecting an OPDS source.';

  @override
  String get searchLibrary => 'Search library';

  @override
  String get filterSource => 'Filter source';

  @override
  String get filterFormat => 'Filter format';

  @override
  String get sortPublications => 'Sort publications';

  @override
  String get noMatchingPublications => 'No matching publications';

  @override
  String get noMatchingPublicationsDescription =>
      'Try another title, author, source, or format.';

  @override
  String get publicationDetails => 'Publication details';

  @override
  String get collapseCollections => 'Collapse collections';

  @override
  String get expandCollections => 'Expand collections';

  @override
  String importSummary(int imported, int duplicates, int unsupported) {
    return '$imported added, $duplicates already in library, $unsupported unsupported.';
  }

  @override
  String unableToAddPublications(String error) {
    return 'Unable to add publications: $error';
  }

  @override
  String get connectOpds => 'Connect OPDS';

  @override
  String get resetZoom => 'Reset zoom';

  @override
  String get readerBackground => 'Reading background';

  @override
  String get readerBackgroundBlack => 'Black';

  @override
  String get readerBackgroundGray => 'Gray';

  @override
  String get readerBackgroundSepia => 'Sepia';

  @override
  String get readerPageGap => 'Page spacing';

  @override
  String get pdfFit => 'Page fit';

  @override
  String get pdfFitPage => 'Fit page';

  @override
  String get pdfFitWidth => 'Fit width';

  @override
  String get pdfScrollDirection => 'Scroll direction';

  @override
  String get pdfVerticalScroll => 'Vertical';

  @override
  String get pdfHorizontalScroll => 'Horizontal';

  @override
  String get pdfPageShadow => 'Page shadow';

  @override
  String get pdfInvertColors => 'Invert page colors';

  @override
  String get diagnostics => 'Diagnostics';

  @override
  String get logLevel => 'Log level';

  @override
  String get logLevelDescription =>
      'Choose how much local diagnostic detail to retain.';

  @override
  String get logDebug => 'Debug';

  @override
  String get logInfo => 'Info';

  @override
  String get logWarning => 'Warning';

  @override
  String get logError => 'Errors only';

  @override
  String get logDirectory => 'Log directory';

  @override
  String get logDirectoryDescription =>
      'Tap to copy the path for local diagnostics.';

  @override
  String get logUnavailable =>
      'Local diagnostics are unavailable for this session.';

  @override
  String get logDirectoryCopied => 'Log directory copied.';

  @override
  String get doneSelecting => 'Done selecting';

  @override
  String get selectBooks => 'Select books';

  @override
  String get selectAll => 'Select all';

  @override
  String get manageCollections => 'Manage collections';

  @override
  String get removeSelectedBooks => 'Remove selected books';

  @override
  String get sortBooks => 'Sort books';

  @override
  String get sortTitle => 'Title';

  @override
  String get sortAuthor => 'Author';

  @override
  String get sortAdded => 'Added time';

  @override
  String get ascending => 'Ascending';

  @override
  String get descending => 'Descending';

  @override
  String get showList => 'Show list';

  @override
  String get showCards => 'Show cards';

  @override
  String get removeFromCollection => 'Remove from this collection';

  @override
  String get systemCollection => 'SYSTEM COLLECTION';

  @override
  String get customCollection => 'COLLECTION';

  @override
  String get makeCollection => 'Make a collection';

  @override
  String get makeCollectionDescription =>
      'Group books you want to revisit, share, or read next.';

  @override
  String get noCollectionBooks => 'No books here yet';

  @override
  String get noCollectionBooksDescription =>
      'Add publications from your library to begin.';

  @override
  String get deleteCollectionTitle => 'Delete collection?';

  @override
  String get name => 'Name';

  @override
  String get optionalDescription => 'Description (optional)';

  @override
  String get create => 'Create';

  @override
  String get editBooks => 'Edit books';

  @override
  String get importBookFirst => 'Import a book into the library first.';

  @override
  String get removeSelectedTitle => 'Remove selected books?';

  @override
  String get sourceLabel => 'Source';

  @override
  String get formatLabel => 'Format';

  @override
  String get sortBy => 'Sort by';

  @override
  String get filterAndSort => 'Filter and sort';

  @override
  String get bookActions => 'Book actions';

  @override
  String get openContinue => 'Open / continue reading';

  @override
  String get details => 'Details';

  @override
  String get toggleFavorite => 'Toggle favorite';

  @override
  String get toggleReadLater => 'Toggle Read later';

  @override
  String get toggleFinished => 'Toggle finished';

  @override
  String get repairLocalFile => 'Repair local file';

  @override
  String get published => 'Published';

  @override
  String get readingProgressLabel => 'Reading progress';

  @override
  String get lastOpened => 'Last opened';

  @override
  String get addedToLibrary => 'Added to library';

  @override
  String get tags => 'Tags';

  @override
  String get noTags => 'No tags';

  @override
  String get descriptionLabel => 'DESCRIPTION';

  @override
  String get aboutBook => 'ABOUT';

  @override
  String get loading => 'Loading…';

  @override
  String get unavailable => 'Unavailable';

  @override
  String get removePublicationTitle => 'Remove from library?';

  @override
  String get removeKeepDownload => 'Remove and keep download';

  @override
  String get removeDeleteDownload => 'Remove and delete download';

  @override
  String get cbzComic => 'CBZ comic';

  @override
  String get comicDirectory => 'Comic directory';

  @override
  String get epubEbook => 'EPUB ebook';

  @override
  String get pdfDocument => 'PDF document';

  @override
  String get plainText => 'Plain text';

  @override
  String get totalPages => 'Total pages';

  @override
  String get chaptersLabel => 'Chapters';

  @override
  String get lengthLabel => 'Length';

  @override
  String get savedReadingPosition => 'Saved reading position';

  @override
  String get notOpenedYet => 'Not opened yet';

  @override
  String get neverOpened => 'Never opened';

  @override
  String get singlePage => 'Single page';

  @override
  String get doublePage => 'Double page';

  @override
  String get endOfBook => 'You have reached the end of the book';

  @override
  String estimatedPageProgress(int current, int total) {
    return 'Page $current of about $total';
  }

  @override
  String unableToLoadCollections(String error) {
    return 'Unable to load collections: $error';
  }

  @override
  String unableToLoadCollection(String error) {
    return 'Unable to load this collection: $error';
  }

  @override
  String collectionBooksCreated(int count, String date) {
    return '$count books · Created $date';
  }

  @override
  String deleteCollectionDescription(String name) {
    return '“$name” will be removed. Your books will stay in the library.';
  }

  @override
  String selectedBooksRemoval(int count) {
    return '$count books will be removed from the library.';
  }

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String bookAdded(String title) {
    return 'Added “$title”.';
  }

  @override
  String fileRepaired(String title) {
    return '“$title” now uses the selected file.';
  }

  @override
  String unableToRepairFile(String error) {
    return 'Unable to repair local file: $error';
  }

  @override
  String removeLocalDescription(String title) {
    return '“$title” will be removed from fBooks, all collections, and saved reading progress. Its original local file will stay on your device.';
  }

  @override
  String removeDownloadDescription(String title) {
    return '“$title” will be removed from fBooks, all collections, and saved reading progress. Choose whether to keep its downloaded file.';
  }

  @override
  String publicationRemoved(String title) {
    return '“$title” was removed from the library.';
  }

  @override
  String publicationRemovedFileRetained(String title) {
    return '“$title” was removed, but its downloaded file could not be deleted.';
  }

  @override
  String unableToRemovePublication(String error) {
    return 'Unable to remove publication: $error';
  }

  @override
  String pagesCount(int count) {
    return '$count pages';
  }

  @override
  String chaptersCount(int count) {
    return '$count chapters';
  }

  @override
  String pageNumber(int page) {
    return 'Page $page';
  }

  @override
  String chapterNumber(int chapter) {
    return 'Chapter $chapter';
  }

  @override
  String resumePageNumber(int page) {
    return 'Resume at page $page';
  }

  @override
  String resumeChapterNumber(int chapter) {
    return 'Resume at chapter $chapter';
  }

  @override
  String pageOfTotal(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String chapterOfTotal(int current, int total) {
    return 'Chapter $current of $total';
  }

  @override
  String get readLaterCollection => 'Read later';

  @override
  String get favoritesCollection => 'Favorites';

  @override
  String get finishedCollection => 'Finished';

  @override
  String get continueReading => 'Continue reading';

  @override
  String get unknownAuthor => 'Unknown author';

  @override
  String get comicLeftToRight => 'Left to right';

  @override
  String get comicRightToLeft => 'Right to left';

  @override
  String get comicVerticalScroll => 'Vertical scroll';

  @override
  String get comicDoublePageHorizontalOnly =>
      'Available in horizontal reading modes.';

  @override
  String get comicArchiveFileNameEncoding => 'Archive file name encoding';

  @override
  String get comicEncodingAutomatic => 'Automatic';

  @override
  String get comicEncodingEucKrUnavailable => 'EUC-KR (unavailable)';

  @override
  String get comicEncodingCp737Greek => 'CP737 (Greek)';

  @override
  String get showTimeInFullscreen => 'Show time in fullscreen';

  @override
  String get viewLocalLibrary => 'View local books';

  @override
  String get catalogListLoadFailed => 'Unable to load configured catalogs.';

  @override
  String get catalogSaveFailed => 'Unable to update the catalog. Please retry.';

  @override
  String get catalogCredentialsLoadFailed =>
      'Unable to load credentials. Retry before editing.';

  @override
  String get catalogAlreadyExists =>
      'This catalog is already configured. Edit the existing entry.';

  @override
  String get catalogConnectionSucceeded => 'Connection succeeded';

  @override
  String get testCatalogConnection => 'Test connection';

  @override
  String currentReadingPosition(String position) {
    return 'Current position · $position';
  }

  @override
  String get mansouDescription =>
      'Connect a Mansou server and import completed comic and novel downloads.';

  @override
  String get mansouAddServer => 'Add Mansou server';

  @override
  String get mansouEditServer => 'Edit server';

  @override
  String get mansouRemoveServer => 'Remove server';

  @override
  String get mansouServerUrl => 'Server URL';

  @override
  String get mansouApiToken => 'API Token (optional)';

  @override
  String get mansouTokenHelp =>
      'Create an API Token in Mansou account settings. Leave blank for servers using AUTH_MODE=none.';

  @override
  String get mansouNoServers => 'No Mansou servers configured.';

  @override
  String get mansouDuplicateServer =>
      'This Mansou server is already configured.';

  @override
  String get mansouInvalidServerUrl =>
      'Enter an HTTP(S) server URL without credentials, a query, or a fragment.';

  @override
  String get mansouServerHasBooks =>
      'Remove this server’s imported books from the library before removing the server.';

  @override
  String get mansouAuthenticationFailed =>
      'Authentication failed. Check the API Token and its expiry.';

  @override
  String get mansouRequestFailed =>
      'Mansou request failed. Check the connection and server version, then retry.';

  @override
  String get mansouCompletedDownloads => 'Completed downloads';

  @override
  String get mansouNoDownloads =>
      'No completed downloads. Finish a comic or novel download in Mansou, then refresh.';

  @override
  String get mansouViewBook => 'View imported book';

  @override
  String mansouImportFormat(String format) {
    return 'Import $format';
  }

  @override
  String get mansouServersLoadFailed =>
      'Unable to load configured Mansou servers. Tap to retry.';

  @override
  String get readerHorizontalScroll => 'Horizontal scroll';

  @override
  String get readerVerticalScroll => 'Vertical scroll';

  @override
  String get readerPaperCurl => 'Page curl';

  @override
  String get readerReadingDirection => 'Reading direction';

  @override
  String get sourcesTitle => 'Sources';

  @override
  String get sourceName => 'Name';

  @override
  String get addSource => 'Add source';

  @override
  String get searchTitle => 'Search';

  @override
  String get searchHistory => 'Search history';

  @override
  String get clearSearchHistory => 'Clear search history';

  @override
  String get searchHistoryLoadFailed =>
      'Search history could not be loaded. Please retry.';

  @override
  String get searchHistorySaveFailed =>
      'Search history could not be updated. Please retry.';

  @override
  String get searchScope => 'Search scope';

  @override
  String get searchAllSources => 'Library and all sources';

  @override
  String get searchPrompt => 'Search titles or authors';

  @override
  String get searchSubmit => 'Search';

  @override
  String get searchStop => 'Stop';

  @override
  String get searchMore => 'Load more';

  @override
  String get sourceBrowseOnly => 'Browse only';

  @override
  String get sourceSearchFailed =>
      'This source could not be loaded. Retry to continue.';

  @override
  String get sourceNoResults => 'No matching publications';

  @override
  String get sourceAddHelp => 'Add a catalog, book server or network folder';

  @override
  String get sourceLocal => 'Local files';

  @override
  String get sourceManage => 'Manage source';

  @override
  String get remoteComicUnavailable =>
      'Online reading is unavailable for this comic. Check the connection or download it to your device.';

  @override
  String get onlineRead => 'Read online';

  @override
  String get addToLibrary => 'Add to library';

  @override
  String get downloadToDevice => 'Download to device';

  @override
  String get serverDownload => 'Server download';

  @override
  String get sourceDownloads => 'Downloads';

  @override
  String get sourceChapters => 'Chapters';

  @override
  String get sourceOnlineAvailable => 'Available online';

  @override
  String get sourceDownloaded => 'Downloaded';

  @override
  String get sourceNotDownloaded => 'Not downloaded';

  @override
  String get sourceChoose => 'Choose source';

  @override
  String get sourceAllTypes => 'All';

  @override
  String get sourceComics => 'Comics';

  @override
  String get sourceBooks => 'Books';

  @override
  String get sourceRemoveFailed =>
      'Could not remove this source. Library items may still reference it.';

  @override
  String get sourceConnectionTest => 'Test connection';

  @override
  String get sourceCancelSearch =>
      'Search stopped. Received results remain available.';

  @override
  String get sourcePending => 'Searching…';

  @override
  String get sourceSearchDone => 'Search complete';

  @override
  String get sourceOpenLibrary => 'View library item';

  @override
  String get searchSources => 'Search sources';

  @override
  String get serverTaskQueued => 'Queued on server';

  @override
  String get serverTaskRunning => 'Downloading on server';

  @override
  String get serverTaskPaused => 'Server download paused';

  @override
  String get serverTaskCompleted => 'Server download complete';

  @override
  String get serverTaskFailed => 'Server download failed';

  @override
  String get serverTaskCancelled => 'Server download cancelled';

  @override
  String get serverTaskPause => 'Pause server download';

  @override
  String get serverTaskResume => 'Resume server download';

  @override
  String get serverTaskCancel => 'Cancel server download';

  @override
  String get readingPositionSaveFailed =>
      'Could not save your reading position. Please retry.';

  @override
  String get mansouSaveFailed =>
      'Could not save the Mansou server. Please retry.';

  @override
  String get credentialStorageUnavailable =>
      'System credential storage could not be accessed. Please retry.';

  @override
  String get readingPositionUnavailable =>
      'The saved reading position could not be restored. This chapter is shown from the beginning. Continuing will save a new position.';

  @override
  String get comicReadingPositionUnavailable =>
      'The saved page could not be uniquely located. The beginning is shown. Continuing will save a new position.';

  @override
  String get searchInBook => 'Search in book';

  @override
  String bookSearchCount(int count) {
    return '$count matches';
  }

  @override
  String bookSearchLimited(int count) {
    return 'Showing the first $count matches. Refine your search for more specific results.';
  }

  @override
  String get bookSearchFailed => 'Search failed. Tap to retry.';

  @override
  String get bookSearchStopped => 'Search stopped';

  @override
  String get bookSearchNoResults => 'No matches found';

  @override
  String get bookmarks => 'Bookmarks';

  @override
  String get addBookmark => 'Add bookmark';

  @override
  String get renameBookmark => 'Rename bookmark';

  @override
  String get bookmarkName => 'Bookmark name';

  @override
  String get bookmarkNameRequired => 'Enter a bookmark name';

  @override
  String get noBookmarks => 'No bookmarks yet';

  @override
  String get bookmarksLoadFailed => 'Could not load bookmarks. Tap to retry.';

  @override
  String get bookmarkWriteFailed => 'Could not update bookmarks. Please retry.';

  @override
  String get bookmarkPositionUnavailable =>
      'Wait until the current reading position is available.';

  @override
  String get footnote => 'Footnote';

  @override
  String get showFootnoteInText => 'Show in text';

  @override
  String get returnToReference => 'Return to reference';

  @override
  String get openFootnoteTarget => 'Open link';

  @override
  String get readingLinkUnavailable =>
      'This link could not be resolved. Your reading position has been kept.';

  @override
  String get annotations => 'Annotations';

  @override
  String get lookupSelection => 'Look Up';

  @override
  String get dictionaryNoResult =>
      'No definition found. Check your installed dictionaries.';

  @override
  String get dictionaryUnavailable => 'The system dictionary is unavailable.';

  @override
  String get dictionaryShortSelection =>
      'Select a word or phrase of up to 64 characters.';

  @override
  String get highlightSelection => 'Highlight';

  @override
  String get addNote => 'Add note';

  @override
  String get annotationNote => 'Note';

  @override
  String get noAnnotations => 'No annotations yet';

  @override
  String get annotationsLoadFailed =>
      'Could not load annotations. Tap to retry.';

  @override
  String get annotationWriteFailed =>
      'Could not save the annotation. Please retry.';

  @override
  String get pairedNavigationEnable => 'Link reading positions';

  @override
  String get pairedNavigationDisable => 'Unlink reading positions';

  @override
  String get pairedNavigationFailed =>
      'Unable to follow the other book. Try linking again.';

  @override
  String get pdfSelectText => 'Select text';

  @override
  String get pdfFinishSelection => 'Finish selecting text';

  @override
  String get epubSelectText =>
      'Select text in the chapter before adding an annotation.';

  @override
  String get epubHighlightsUnavailable =>
      'Some highlights cannot be shown in the original layout. You can still view and edit them in Annotations.';

  @override
  String get selectionPositionUnavailable =>
      'This selection cannot be mapped to a stable text range.';

  @override
  String get highlightYellow => 'Yellow';

  @override
  String get highlightGreen => 'Green';

  @override
  String get highlightBlue => 'Blue';

  @override
  String get highlightPink => 'Pink';

  @override
  String get readingActions => 'Reading actions';

  @override
  String get exportAnnotations => 'Export filtered annotations';

  @override
  String get annotationsExported => 'Annotations exported';

  @override
  String get annotationExportFailed =>
      'Could not export annotations. Please retry.';

  @override
  String get allAnnotationColors => 'All colors';

  @override
  String get notesOnly => 'With notes';

  @override
  String get noMatchingAnnotations => 'No annotations match these filters';

  @override
  String get readerFont => 'Font';

  @override
  String get readerFallbackFont => 'Fallback font for missing glyphs';

  @override
  String get readerFontSystem => 'System default';

  @override
  String get readerFontSerif => 'Serif';

  @override
  String get readerFontMono => 'Monospaced';

  @override
  String get readerFontImport => 'Import TTF / OTF';

  @override
  String get readerFontImportFailed =>
      'Font import failed. Choose a valid TTF or OTF file up to 40 MiB and retry.';

  @override
  String get readerFontsRetry => 'Could not load fonts. Tap to retry.';

  @override
  String get readerFontUnavailable => 'Unavailable';

  @override
  String get readerFontFallbackNotice =>
      'The selected font is unavailable. System fallback is being used.';

  @override
  String get readerPreferencesRetry =>
      'Could not load reading preferences. Tap to retry.';

  @override
  String get readerBookOnly => 'Settings for this book only';

  @override
  String get readerBookOverrideHint =>
      'This book uses independent settings. Turn off to restore current global defaults.';

  @override
  String get readerGlobalHint =>
      'Changes update the global defaults for books using inherited settings.';

  @override
  String get readerParagraphSpacing => 'Paragraph spacing';

  @override
  String get readerFirstLineIndent => 'First-line indent (characters)';

  @override
  String get readerLetterSpacing => 'Letter spacing';

  @override
  String get readerTopMargin => 'Top margin';

  @override
  String get readerBottomMargin => 'Bottom margin';

  @override
  String get readerAlignment => 'Alignment';

  @override
  String get readerAlignStart => 'Start';

  @override
  String get readerAlignJustify => 'Justified';

  @override
  String get readerAlignCenter => 'Centered';

  @override
  String get readerAlignDefault => 'Default';

  @override
  String get readerFontDefault => 'Publication / system default';

  @override
  String get dataManagement => 'Data management';

  @override
  String get remoteBackup => 'Encrypted WebDAV backup';

  @override
  String get remoteBackupUpload => 'Encrypt and upload';

  @override
  String get remoteBackupPreview => 'Download and preview';

  @override
  String get remoteBackupInfo =>
      'Manual uploads include notes, quotes, search history, source paths, covers and fonts. Book files are excluded. Maximum encrypted size is 32 MiB.';

  @override
  String get remoteBackupSecret =>
      'The ID is visible to the server. Keep the ID and your separate passphrase. A lost passphrase cannot be recovered.';

  @override
  String get remoteBackupId => 'Backup ID';

  @override
  String get remoteBackupRoot => 'Separate HTTPS backup folder';

  @override
  String get remoteBackupPassword => 'WebDAV password';

  @override
  String get remoteBackupPassphrase => 'Backup passphrase (12+ characters)';

  @override
  String get remoteBackupRepeat => 'Repeat backup passphrase';

  @override
  String get remoteBackupMismatch => 'The passphrases do not match.';

  @override
  String get remoteBackupInput =>
      'Fill all fields. Use 1–48 letters A–Z, digits, hyphens or underscores for the ID. Choose a passphrase different from your WebDAV password.';

  @override
  String get remoteBackupDirectory =>
      'Use a separate HTTPS folder that does not overlap a file source or progress folder.';

  @override
  String get remoteBackupExists =>
      'This ID already exists. Choose another to avoid overwriting it.';

  @override
  String get remoteBackupMissing =>
      'Backup not found. Check the folder and ID.';

  @override
  String get remoteBackupLimit => 'Backup exceeds 32 MiB or the server limit.';

  @override
  String get remoteBackupInvalid =>
      'Incorrect passphrase or damaged backup. Nothing was restored.';

  @override
  String get remoteBackupFailed =>
      'Operation failed. Check the network, folder permissions and device storage.';

  @override
  String get remoteBackupPending =>
      'Upload unconfirmed. Download this ID to check before uploading again.';

  @override
  String get remoteBackupVerified => 'Upload verified. Keep this backup ID';

  @override
  String get remoteBackupSending => 'Encrypting, uploading and verifying…';

  @override
  String get remoteBackupReceiving => 'Downloading, decrypting and verifying…';

  @override
  String get backupRestore => 'Backup and restore';

  @override
  String get backupExportTitle => 'Export backup';

  @override
  String get backupRestoreTitle => 'Restore from backup';

  @override
  String get backupContents =>
      'Includes library metadata, progress, collections, bookmarks, annotations, reading statistics, settings and fonts.';

  @override
  String get backupIncludeBooks => 'Include available local book files';

  @override
  String get backupMergePolicy =>
      'Restores merge data and keep local records on conflicts. Credentials held in secure storage need to be entered again.';

  @override
  String get backupExport => 'Export to a folder or system share sheet';

  @override
  String get backupChoose => 'Choose and validate a backup';

  @override
  String get backupApply => 'Merge and restore';

  @override
  String get backupCreating => 'Creating backup…';

  @override
  String get backupChecking => 'Validating backup…';

  @override
  String get backupRestoring => 'Restoring…';

  @override
  String get backupSaved => 'Backup saved to the selected folder.';

  @override
  String get backupShared => 'Backup handed to the system share sheet.';

  @override
  String get backupSettingsPending =>
      'The library is preserved. Some settings still need recovery.';

  @override
  String get backupRecoveryDone => 'Pending recovery completed.';

  @override
  String get backupRelinkHint =>
      'Books without packaged files retain source hints. Relink them using Repair in the library.';

  @override
  String backupFailed(String error) {
    return 'Backup operation failed. $error';
  }

  @override
  String backupRestored(int added, int kept) {
    return 'Added $added books and kept $kept local books.';
  }

  @override
  String backupPreview(
    int books,
    int bookmarks,
    int notes,
    int files,
    int missing,
  ) {
    return '$books books · $bookmarks bookmarks · $notes annotations\n$files packaged files · $missing unpackaged or unavailable files';
  }

  @override
  String get readerAssistance => 'Reading assistance and keys';

  @override
  String get readerAutoScroll => 'Auto scroll';

  @override
  String get readerAutoScrollHint =>
      'Available in continuous scroll mode. Manual input, panels and backgrounding pause scrolling. Start again to resume. Comics pause at the end of the current chapter.';

  @override
  String get readerRuler => 'Reading ruler';

  @override
  String get readerFocusBand => 'Focus band';

  @override
  String get readerStartScroll => 'Start scrolling';

  @override
  String get readerPauseScroll => 'Pause scrolling';

  @override
  String get readerAutoScrollFailed =>
      'Scrolling failed. Start again to retry.';

  @override
  String get readerAssistanceSaveFailed =>
      'Could not save assistance settings. Try again.';

  @override
  String get readerGuidePosition => 'Guide position';

  @override
  String get readerFocusHeight => 'Focus band height';

  @override
  String get readerInputBindings => 'Reading keys';

  @override
  String get readerVolumeKeys => 'Volume keys to turn pages';

  @override
  String get readerVolumeKeysHint =>
      'Volume up goes back, volume down goes forward. One page per press.';

  @override
  String get readerVolumeKeysFailed =>
      'Unable to configure volume keys. Turn this setting off and on to retry.';

  @override
  String get readerInputHint =>
      'Select an action and press a key or chord. Text fields and panels retain their own keys. Some device keys are handled by the operating system.';

  @override
  String get readerPressShortcut => 'Press a key or chord. Escape cancels.';

  @override
  String get readerShortcutConflict =>
      'This key is assigned to another reading action. Choose another key.';

  @override
  String get readerShortcutDisabled => 'Disabled';

  @override
  String get readerDisableShortcut => 'Disable this key';

  @override
  String get readerResetShortcuts => 'Reset reading keys';

  @override
  String get readingStatistics => 'Reading statistics';

  @override
  String get readingTimerPreparing => 'Waiting for content';

  @override
  String get readingTimerCounting => 'Timing';

  @override
  String get readingTimerIdle => 'Idle';

  @override
  String get readingTimerManualPause => 'Paused';

  @override
  String get readingTimerWaiting => 'Waiting for activity';

  @override
  String get readingTimerPause => 'Pause timer';

  @override
  String get readingTimerResume => 'Resume timer';

  @override
  String get readingStatsSavePending => 'Statistics pending';

  @override
  String get readingStatsOperationFailed =>
      'Statistics operation failed. Try again.';

  @override
  String get readingStatsRules => 'How statistics work';

  @override
  String get readingStatsPolicy =>
      'Opening a panel or leaving the app pauses the timer. Interact with the page to resume. After a manual pause, tap Resume timer.\n\nReading a page for 3 seconds counts as one visit. Rereading counts again. Text page counts vary by layout.';

  @override
  String get readingIdleTimeout => 'Pause timer after inactivity';

  @override
  String readingIdleSummary(int minutes) {
    return 'Pause after $minutes min';
  }

  @override
  String readingIdleMinutes(int minutes) {
    return '$minutes minutes';
  }

  @override
  String get readingCurrentSession => 'This session';

  @override
  String get readingStatsHistory => 'Reading history';

  @override
  String get readingTimerSettings => 'Timer settings';

  @override
  String readingStatsTotals(String duration, int pages) {
    return 'Total $duration  ·  $pages page visits';
  }

  @override
  String readingEstimatedRemaining(String duration) {
    return 'About $duration left';
  }

  @override
  String get readingEstimateUnavailable =>
      'Estimate available after 3 page visits';

  @override
  String get readingStatsEmpty => 'No previous sessions';

  @override
  String get readingStatsClear => 'Clear all statistics';

  @override
  String get readingStatsClearConfirm =>
      'Clear reading statistics and history for all books. Active sessions restart from zero.';

  @override
  String get readingStatsUnavailable => 'Statistics unavailable';

  @override
  String get parallelReading => 'Parallel reading';

  @override
  String get openCompanionBook => 'Open another book alongside';

  @override
  String get closeActiveBook => 'Close active book';

  @override
  String get noCompanionBooks => 'No other readable books';

  @override
  String get sharedImportRetained =>
      'Shared files remain in the import queue. Retry now or reopen the app.';

  @override
  String get urlImportTitle => 'Import from URL';

  @override
  String get urlImportAddress => 'Book or article URL';

  @override
  String get urlImportInvalid => 'Enter an HTTP or HTTPS URL.';

  @override
  String get urlImportDownloading => 'Downloading…';

  @override
  String get urlImportWebDocument =>
      'Markdown documents require their resources. Import the document folder.';

  @override
  String get readerFormulaUnavailable => 'Formula unavailable';

  @override
  String get readerDirection => 'Reading direction';

  @override
  String get readerDirectionAutomatic => 'Book declaration / global default';

  @override
  String get readerDirectionLtr => 'Left to right';

  @override
  String get readerDirectionRtl => 'Right to left';

  @override
  String get previewVerticalLayout => 'Preview vertical text';

  @override
  String get verticalSelectEnd => 'Tap the end';

  @override
  String get verticalGoToText => 'Go to text';

  @override
  String get previewFixedLayout => 'Preview layout';

  @override
  String get readerFixedLayoutNotice =>
      'This chapter declares a fixed layout. It is displayed as reflowable content, so text and image positions may change.';

  @override
  String get epubZoomToSelect => 'Zoom in to select between nearby passages.';

  @override
  String get epubPageLayout => 'EPUB page layout';

  @override
  String get epubReflow => 'Reflowable';

  @override
  String get epubAutoLayout => 'Automatic (verified pages)';

  @override
  String get epubPreferFixed => 'Prefer fixed layout';

  @override
  String get plainTextVertical =>
      'Vertical text for plain chapters in TXT, MOBI and FB2';

  @override
  String get epubEngine => 'Open EPUB / KF8 with';

  @override
  String get epubFlutter => 'Standard reader';

  @override
  String get epubAutoEngine => 'Automatic';

  @override
  String get epubOriginalResume =>
      'Closing resumes at the verified text position.';

  @override
  String get epubOriginalPosition =>
      'Original layout opens by chapter. Closing restores your previous position.';

  @override
  String get epubOpenChapter => 'Open this chapter in the standard reader';

  @override
  String get epubOriginal => 'Original layout';

  @override
  String get epubStandard => 'Return to standard reading';

  @override
  String get epubOriginalFailed =>
      'Unable to load this chapter in its original layout. Your reading position is unchanged.';

  @override
  String get epubWritingMode => 'EPUB writing mode';

  @override
  String get epubFollowAuthor => 'Follow author';

  @override
  String get epubHorizontal => 'Force horizontal';

  @override
  String get epubVertical => 'Force vertical';

  @override
  String get epubVerticalUnavailable =>
      'This chapter cannot be displayed vertically. Showing horizontal text.';

  @override
  String get readerVerticalLayoutNotice =>
      'This chapter declares vertical writing and is displayed horizontally.';

  @override
  String get readerFixedAndVerticalLayoutNotice =>
      'This chapter declares fixed layout and vertical writing. It is displayed as horizontal reflowable content, so text, image positions, and column order may change.';

  @override
  String get audioPlaying => 'Playing';

  @override
  String get audioPaused => 'Paused';

  @override
  String get audioCompleted => 'Playback finished';

  @override
  String get audioFailedStatus => 'Playback failed';

  @override
  String get epubImages => 'Chapter images';

  @override
  String get epubBookColors => 'Book colors';

  @override
  String get epubMedia => 'Chapter media';

  @override
  String get epubMediaEmpty => 'This chapter contains no audio or video.';

  @override
  String get epubMediaUnavailable =>
      'This media is missing or cannot be played on this device.';

  @override
  String get epubAudio => 'Audio';

  @override
  String get epubVideo => 'Video';

  @override
  String get audioPlay => 'Play';

  @override
  String get audioPause => 'Pause';

  @override
  String get mediaMute => 'Mute';

  @override
  String get mediaUnmute => 'Unmute';

  @override
  String get audioStop => 'End playback';

  @override
  String get audioPreviousTrack => 'Previous track';

  @override
  String get audioNextTrack => 'Next track';

  @override
  String get audioTitle => 'Audiobook';

  @override
  String get audioImport => 'Import audio files';

  @override
  String get audioPairingHint =>
      'Import MP3, M4A or M4B tracks for this book. Audio and text resume independently. Import the original file again to repair a missing track.';

  @override
  String get audioEmpty => 'No audio tracks paired with this book.';

  @override
  String get audioFailed =>
      'Audio unavailable. Retry playback or import the original file again.';

  @override
  String get audioRestart => 'Play from the beginning';

  @override
  String get audioStartOnly => 'Play from beginning only';

  @override
  String get audioStartOnlyHint =>
      'This file cannot seek or resume after reopening. Playback starts from the beginning; your saved progress will not move backwards.';

  @override
  String get speechSystem => 'System';

  @override
  String get speechEnable => 'Enable for this session';

  @override
  String get speechOffline => 'Switch to offline speech';

  @override
  String get speechEdgeName => 'Edge';

  @override
  String get speechEdge => 'Edge online speech (experimental)';

  @override
  String get speechEdgeConfirm => 'Enable experimental Edge speech?';

  @override
  String get speechEdgePrivacy =>
      'For non-commercial use only. This fetches voices online. During playback, the app sends each current passage to Microsoft. Previews send only a fixed sample. Select System or restart the app to return to offline speech.';

  @override
  String get speechEdgeError =>
      'Online speech failed. Check the network and book files, or switch to offline speech and resume.';

  @override
  String get speechMimo => 'MiMo';

  @override
  String get speechMimoConfirm => 'Enable Xiaomi MiMo speech?';

  @override
  String get speechMimoPrivacy =>
      'During playback, the app sends each current passage to Xiaomi MiMo. Previews send only a fixed sample. Both may incur charges. Your key is stored securely on this device. Restarting the app restores offline speech.';

  @override
  String get speechMimoKey => 'MiMo API key';

  @override
  String get speechMimoKeyInvalid =>
      'Check the MiMo API key for spaces or invalid characters.';

  @override
  String get speechMimoKeySaved => 'MiMo API key saved';

  @override
  String get speechMimoKeyDelete =>
      'Delete the MiMo API key saved on this device?';

  @override
  String get speechMimoKeyChange =>
      'Changing or deleting your key pauses MiMo playback and switches to system speech.';

  @override
  String get speechMimoError =>
      'MiMo speech failed. Check your API key, balance, and network, then retry or switch to offline speech.';

  @override
  String get speechTitle => 'Read aloud';

  @override
  String get speechPause => 'Pause';

  @override
  String get speechPlay => 'Resume';

  @override
  String get speechStop => 'End playback and clear queue';

  @override
  String get speechPlaying => 'Reading aloud';

  @override
  String get speechPaused => 'Paused';

  @override
  String get speechCompleted => 'Playback finished';

  @override
  String get speechFailed => 'Playback failed';

  @override
  String get speechFromHere => 'Read from current position';

  @override
  String get speechAddQueue => 'Add book to queue';

  @override
  String get speechErrorHint =>
      'Check installed offline voices and book files, then retry.';

  @override
  String get speechPrevious => 'Previous passage';

  @override
  String get speechNext => 'Next passage';

  @override
  String get speechFollow => 'Follow the spoken passage';

  @override
  String get speechRate => 'Speech rate';

  @override
  String get voicePicker => 'Choose voice';

  @override
  String get voiceLanguages => 'Language and region';

  @override
  String get voiceAllLanguages => 'All languages';

  @override
  String get voiceAll => 'All';

  @override
  String get voiceFemale => 'Female';

  @override
  String get voiceMale => 'Male';

  @override
  String get voiceSearch => 'Search voices, languages or codes';

  @override
  String get voiceRecent => 'Recently used';

  @override
  String get voicePreview => 'Preview';

  @override
  String get voiceStop => 'Stop preview';

  @override
  String get voiceEmpty => 'No matching voices';

  @override
  String get voiceReset => 'Clear filters';

  @override
  String get voicePreviewFailed => 'Preview failed. Try again.';

  @override
  String get voiceUnavailable => 'Could not load voices. Try again.';

  @override
  String get speechVoice => 'Offline voice';

  @override
  String get speechSystemVoice => 'System language voice';

  @override
  String get speechQueue => 'Playback queue';

  @override
  String get wifiTransferTitle => 'Wi-Fi transfer';

  @override
  String get wifiTransferHelp =>
      'Connect your computer to the same local network. Open the address in a browser and enter the connection code. Supports CBZ, EPUB, PDF, TXT, MOBI, FB2, MP3, M4A and M4B files, up to 2 GiB each. Transfers are unencrypted; use a trusted local network. Reception stops after 10 idle minutes. Uploading and importing pause the idle timer.';

  @override
  String get wifiCopyAddress => 'Copy address';

  @override
  String get wifiConnectionCode => 'Connection code';

  @override
  String get wifiTransferRunning =>
      'Receiving is enabled. Keep Fbooks in the foreground on mobile. Received books are imported automatically.';

  @override
  String get wifiNoAddress =>
      'No local IPv4 address found. Connect to Wi-Fi and retry.';

  @override
  String get wifiNetworkAddress => 'Network address';

  @override
  String get wifiQueueHelp =>
      'Received files are imported automatically. Failed files are kept for retry in Transfers.';

  @override
  String get wifiTransferError =>
      'Transfer failed. Check the local network and available storage, then retry.';

  @override
  String get wifiStopTransfer => 'Stop receiving';

  @override
  String get wifiStartTransfer => 'Start receiving';

  @override
  String wifiPendingFiles(int count) {
    return '$count files pending import';
  }

  @override
  String get mediaOverlayTitle => 'EPUB narration';

  @override
  String get mediaOverlayStart => 'Play EPUB narration';

  @override
  String get mediaOverlayRestart => 'Restart EPUB narration';

  @override
  String get mediaOverlayFollow => 'Follow narrated passages';

  @override
  String get mediaOverlayCue => 'Narration cue';

  @override
  String get audioOpenPlayer => 'Open player';

  @override
  String get audiobookshelfAddServer => 'Add Audiobookshelf server';

  @override
  String get audiobookshelfApiToken => 'API Token';

  @override
  String get audiobookshelfReportListening => 'Report listening history';

  @override
  String get audiobookshelfReportListeningHelp =>
      'Send listening times and positions when playback pauses or ends. Offline sessions retry later and may update server progress. Turning this off discards unsent sessions.';

  @override
  String get audiobookshelfTokenHelp =>
      'Enter an Audiobookshelf API token. Download permission follows the server account.';

  @override
  String get audiobookshelfLibraries => 'Audiobook libraries';

  @override
  String get audiobookshelfSaveFailed =>
      'Could not save the Audiobookshelf server. Retry to continue.';

  @override
  String get audiobookshelfTokenRequired => 'Enter an API token.';

  @override
  String get audiobookshelfDuplicateServer =>
      'This Audiobookshelf server is already configured.';

  @override
  String get metadataEdit => 'Edit book metadata';

  @override
  String get metadataTitle => 'Title';

  @override
  String get metadataAuthors => 'Authors';

  @override
  String get metadataDescription => 'Description';

  @override
  String get metadataPublisher => 'Publisher';

  @override
  String get metadataLanguage => 'Language';

  @override
  String get metadataIdentifier => 'ISBN / GTIN';

  @override
  String get metadataSeries => 'Series';

  @override
  String get metadataSeriesNumber => 'Series number';

  @override
  String get metadataRating => 'Rating';

  @override
  String get metadataUnrated => 'Not rated';

  @override
  String get metadataClearRating => 'Clear rating';

  @override
  String get metadataFollowSource => 'Restore source value';

  @override
  String get metadataOnePerLine => 'One item per line';

  @override
  String get metadataDateHint => 'YYYY-MM-DD';

  @override
  String get metadataInvalidTitle => 'Enter a title.';

  @override
  String get metadataInvalidDate => 'Enter a valid date as YYYY-MM-DD.';

  @override
  String get metadataSaveFailed =>
      'Unable to save. Your edits are retained; please retry.';

  @override
  String get metadataConflict =>
      'This book was edited elsewhere. Reopen the editor to load the latest changes.';

  @override
  String get metadataMissing => 'This book is no longer in the library.';

  @override
  String get sortRating => 'Rating';

  @override
  String get metadataOverrideHint =>
      'Your edits are kept when source metadata is refreshed. Use the reset icon to follow the source again.';

  @override
  String get publicationShareFile => 'Share book file';

  @override
  String get publicationShareMetadata => 'Share book information';

  @override
  String get publicationSaveFile => 'Export book copy';

  @override
  String get publicationSaveMetadata => 'Export book information';

  @override
  String get publicationReveal => 'Show in file manager';

  @override
  String get publicationFileMenu => 'Book file actions';

  @override
  String get publicationFileBusy => 'Preparing file…';

  @override
  String get publicationFileFailed =>
      'Unable to complete the file action. Check that the local file is available, then retry.';

  @override
  String get publicationCopySaved => 'Copy exported.';

  @override
  String get publicationFileLocation => 'Local file';

  @override
  String get publicationManagedFile => 'Managed by Fbooks';

  @override
  String get publicationOriginalFile => 'Original local file';

  @override
  String get publicationNoLocalFile => 'Not available locally';

  @override
  String get importFolder => 'Import folder';

  @override
  String get importImageFolder => 'Import image folder';

  @override
  String get imageFolderDescription =>
      'Copy supported images into a comic book. The source folder is kept unchanged.';

  @override
  String get collectionMembershipLoadFailed =>
      'Collection membership could not be loaded. Retry before changing it.';

  @override
  String get collectionMembershipSaveFailed =>
      'Unable to update this collection. No changes were saved. Retry.';

  @override
  String get browseSourceChanged =>
      'The source configuration changed. Open the source again to continue.';

  @override
  String get browseNoSources =>
      'Add a catalog, book server or network folder in Sources to start browsing.';

  @override
  String get importLocalFiles => 'Local files';

  @override
  String get mansouManageSources => 'Manage server sources';

  @override
  String mansouAdministrationScope(String server) {
    return 'Server: $server. Changes apply to everyone using this server; search scope is a local preference.';
  }

  @override
  String get mansouAllEnabledStates => 'All states';

  @override
  String get mansouSourceEnabled => 'Enabled';

  @override
  String get mansouSourceDisabled => 'Disabled';

  @override
  String get mansouFavoriteSources => 'Favorites';

  @override
  String mansouSourcesSelected(int count) {
    return '$count selected';
  }

  @override
  String get mansouEnableSources => 'Enable';

  @override
  String get mansouDisableSources => 'Disable';

  @override
  String mansouSourceChangesFailed(int count) {
    return '$count source changes failed. Retry keeps the original target.';
  }

  @override
  String get mansouHealthUnknown => 'Health unknown';

  @override
  String get mansouHealthAvailable => 'Recently available';

  @override
  String get mansouHealthUnstable => 'Intermittent errors';

  @override
  String get mansouHealthSuspectedBroken => 'Suspected failure';

  @override
  String get mansouHealthRestricted => 'Access restricted';

  @override
  String get mansouSourceLimited => 'Limited capabilities';

  @override
  String get mansouQualityObserving => 'Observing';

  @override
  String get mansouQualityNormal => 'Normal quality';

  @override
  String get mansouQualityPreferred => 'Preferred quality';

  @override
  String get mansouQualityDegraded => 'Degraded quality';

  @override
  String get mansouQualityIsolated => 'Quality cooldown';

  @override
  String get mansouSearchSelectionUnavailable =>
      'Some selected server sources are no longer available. Review your search scope.';

  @override
  String get mansouNoSources => 'No matching sources';

  @override
  String get collapsePlayback => 'Collapse player';

  @override
  String get expandPlayback => 'Expand player';

  @override
  String get transferTasks => 'Transfers';

  @override
  String get transferAll => 'All';

  @override
  String get transferDownloads => 'Downloads';

  @override
  String get transferClearFinished => 'Clear finished tasks';

  @override
  String get transferEmpty => 'No transfer tasks';

  @override
  String get transferWaiting => 'Waiting to transfer';

  @override
  String get transferReceiving => 'Receiving';

  @override
  String get transferWaitingImport => 'Waiting to import';

  @override
  String get transferCompleted => 'Added to library';

  @override
  String get transferDuplicate => 'Already in library';

  @override
  String get transferFailed => 'Failed';

  @override
  String get transferCancelled => 'Cancelled';

  @override
  String get transferSkipped => 'Skipped';

  @override
  String get transferSkip => 'Skip';

  @override
  String get transferFailureHelp => 'Processing failed. Retry to continue.';

  @override
  String get transferStorageLow =>
      'Not enough device storage. Free space and retry.';

  @override
  String get transferStorageUnavailable =>
      'Device storage could not be checked. Reception is paused; retry later.';

  @override
  String get wifiTransferSecurity =>
      'Transfers are unencrypted. Use a trusted local network.';

  @override
  String get transferWaitingUpload => 'Waiting for browser upload';

  @override
  String get transferImportFailureHelp =>
      'The received file is kept. Retry import, or skip to remove this pending file.';

  @override
  String get transferUploadFailureHelp =>
      'Upload did not finish. Continue in the original browser, or skip this book.';

  @override
  String get audioSeries => 'Audiobook series';

  @override
  String get audioStandalone => 'Standalone audiobooks';

  @override
  String audioBooksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0';
  }

  @override
  String audioTracksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks',
      one: '1 track',
    );
    return '$_temp0';
  }

  @override
  String get defaultCovers => 'Default covers';

  @override
  String get defaultCoversDescription =>
      'Used only when a book has no usable cover.';

  @override
  String get bookDefaultCover => 'Book default cover';

  @override
  String get audiobookDefaultCover => 'Audiobook default cover';

  @override
  String get coverStyleInk => 'Ink wash';

  @override
  String get coverStyleColor => 'Color';

  @override
  String get coverStyleSaveFailed =>
      'Could not save cover selection. Please try again.';

  @override
  String get bookSeries => 'Series';

  @override
  String get booksWithoutSeries => 'Without a series';

  @override
  String seriesBooksCount(int count) {
    return '$count books';
  }

  @override
  String get audioImportOrganization => 'Organize audio import';

  @override
  String get audioImportOrganizationHint =>
      'Audio files may be tracks of one book. Choose how to organize them.';

  @override
  String get audioImportAsBook => 'Import as one audiobook';

  @override
  String get audioImportToBook => 'Add to an existing audiobook';

  @override
  String get audioImportSeparately => 'Import each file separately';

  @override
  String get audioChooseTargetBook => 'Choose an audiobook';

  @override
  String get audioImportOrderHint =>
      'Files are sorted by number in their names. Adjust the playback order if needed.';

  @override
  String get audioMoveUp => 'Move up';

  @override
  String get audioMoveDown => 'Move down';

  @override
  String get audioConfirmImport => 'Import';

  @override
  String get audioOrganizeTracks => 'Organize tracks';

  @override
  String get audioOrganizationHint =>
      'Change playback order or select tracks to move to another audiobook. Related playback stops and keeps its position.';

  @override
  String get audioOrganizationConflict =>
      'The books or tracks changed, or the destination contains the same audio. Review the tracks before trying again.';

  @override
  String get audioOrganizationFailed =>
      'Could not finish organizing. Check the books and files before trying again.';

  @override
  String get audioMoveTracks => 'Move to another audiobook';

  @override
  String get audioNoTargetBook =>
      'There are no other downloaded audiobooks. Import the destination book first.';

  @override
  String audioMoveTracksConfirmation(int count, String title) {
    return 'Move $count tracks to “$title”? Files and playback positions are retained. If the original book becomes empty, its reading history and collection memberships are merged and the empty entry is removed. Destination book metadata is retained.';
  }

  @override
  String get openSeries => 'Open series';

  @override
  String get selectSeriesBooks => 'Select books in series';

  @override
  String get seriesActions => 'Series actions';

  @override
  String get groupBooksBySeries => 'Books: group by series';

  @override
  String get showIndividualBooks => 'Books: show individually';

  @override
  String get bookGroupingSaveFailed =>
      'Could not save the library view. Please try again.';

  @override
  String get ordinaryBooksLabel => 'Books';

  @override
  String get annotationValid => 'Valid';

  @override
  String get annotationPending => 'Pending confirmation';

  @override
  String get annotationUnlocatable => 'Unable to locate';

  @override
  String get annotationPendingDescription =>
      'The original annotation is retained. Its position in this content has not been confirmed.';

  @override
  String get annotationUnlocatableDescription =>
      'The content or position has changed. The original annotation is retained.';

  @override
  String get versionReaderSuspended =>
      'This book version has changed. Close and reopen the reader.';

  @override
  String get publicationVersions => 'Versions and updates';

  @override
  String get versionAdd => 'Add new version';

  @override
  String get versionStoragePolicy =>
      'Old originals are kept during an update for annotation migration and recovery. After reviewing annotations, finish the update to clear them. Keeping old originals long term is optional. Original quotes and migration history are retained.';

  @override
  String get versionFinishUpdate => 'Finish update and clear old originals';

  @override
  String get versionHistoryEmpty =>
      'No version history yet. Adding a version first saves the current available original.';

  @override
  String versionNumber(int number) {
    return 'Version $number';
  }

  @override
  String get versionCurrent => 'Current reading version';

  @override
  String get versionOriginalMissing => 'Original not retained';

  @override
  String get versionKeepOriginal => 'Keep this original long term';

  @override
  String get versionUseOriginal => 'Switch to this version';

  @override
  String get versionSwitchMessage =>
      'The reading position will be saved and read-aloud stopped before switching. Each version has its own progress. Reopen existing readers afterward.';

  @override
  String get versionClearOriginals => 'Clear old originals';

  @override
  String versionCleanupMessage(int count, String size) {
    return 'Clear $count originals to free about $size. Review annotations in the new version first. Original annotations, quotes and migration history remain, but the full text of these versions and a complete update rollback will no longer be available. This cannot be undone.';
  }

  @override
  String get versionOperationFailed =>
      'The operation did not complete. Close readers for this book, check the original, and reopen this page.';

  @override
  String get annotationMigrationChoose => 'Create or migrate an annotation';

  @override
  String get annotationCreateNew => 'Create new annotation';

  @override
  String get annotationMigrationPreview =>
      'Confirm the new annotation position';

  @override
  String get annotationMigrationExplanation =>
      'You selected this new position. The original annotation and quote will be preserved. Confirm to use this target; undo is available in the annotation menu.';

  @override
  String get annotationOriginalQuote => 'Original quote';

  @override
  String get annotationTargetQuote => 'Target quote';

  @override
  String get annotationConfirmMigration => 'Confirm new position';

  @override
  String get annotationMigrationConfirmed =>
      'New position confirmed; original quote retained';

  @override
  String get annotationUndoMigration => 'Undo this migration';

  @override
  String get annDifferencesTitle => 'Review and migrate annotations';

  @override
  String get annDifferencesExplanation =>
      'Unique, unchanged selections are restored automatically. Changed or ambiguous selections need your review. Original annotations and quotes are retained.';

  @override
  String annDifferencesProgress(int completed, int total) {
    return 'Checking annotations: $completed / $total';
  }

  @override
  String get annDifferencesSaving => 'Saving verified positions…';

  @override
  String annDifferencesSummary(
    int restored,
    int valid,
    int pending,
    int missing,
  ) {
    return 'Restored: $restored · Already valid: $valid · Needs review: $pending · Unable to locate: $missing';
  }

  @override
  String get annDifferencesCancelled =>
      'Analysis cancelled. No migration was saved.';

  @override
  String get annDifferencesRestored => 'Automatically restored';

  @override
  String get annDifferencesUndo => 'Undo this batch of automatic migrations';

  @override
  String get annDifferencesUndone =>
      'This batch was undone. Original annotations and migration history are retained.';

  @override
  String get annDifferencesOpenReader =>
      'Open latest version to select a new position';

  @override
  String get annDifferencesManualHelp =>
      'Select the new text in the reader, choose Highlight or Add note, then choose the original annotation and confirm the comparison.';

  @override
  String get annDifferencesCurrentContext => 'Current text for comparison';

  @override
  String get annDifferencesSourceQuote => 'Quote in the source version';

  @override
  String get annDifferencesTruncated =>
      'Excerpt shown. Open the latest version to review the full text.';

  @override
  String get annDifferencesChapterAmbiguous =>
      'The corresponding chapter or page could not be determined uniquely.';

  @override
  String get annDifferencesChanged =>
      'The selection changed, was removed, or has more than one possible position.';

  @override
  String get annDifferencesBudget =>
      'This section needs manual review before its position can be confirmed.';

  @override
  String get annDifferencesOrder =>
      'The order of this selection changed across chapters or pages. Select a new range to confirm it.';

  @override
  String get annDifferencesNone => 'There are no annotations to migrate.';

  @override
  String get annDifferencesPreviousDecision =>
      'A previous migration or undo is retained for this version. Select a new position to confirm another change.';

  @override
  String get epubCfiTitle => 'CFI location';

  @override
  String get epubCfiInput => 'Paste EPUB CFI';

  @override
  String get epubCfiValidate => 'Validate and preview';

  @override
  String get epubCfiJump => 'Go to this text';

  @override
  String get epubCfiHint =>
      'Verify that this text belongs to the intended book version before continuing.';

  @override
  String get epubCfiFailure =>
      'This location cannot be mapped reliably in the current book.';

  @override
  String get kavitaAddServer => 'Add Kavita server';

  @override
  String get kavitaApiToken => 'Auth Key';

  @override
  String get kavitaTokenHelp => 'Enter an Auth Key from Kavita user settings.';

  @override
  String get kavitaLibraries => 'Libraries';

  @override
  String get kavitaSaveFailed => 'Could not save the Kavita server.';

  @override
  String get kavitaTokenRequired => 'Auth Key is required.';

  @override
  String get kavitaDuplicateServer => 'This Kavita server already exists.';

  @override
  String get kavitaDiscoveryOnly =>
      'Choose an original file in a chapter to download and read locally.';

  @override
  String get kavitaAuthenticationFailed =>
      'Authentication failed. Check the Auth Key and library permissions, then retry.';

  @override
  String get kavitaSearchPrompt => 'Search publication titles';

  @override
  String get kavitaOriginalChanged =>
      'The server original has changed. Existing reading records are preserved. Use an explicit version update.';

  @override
  String get kavitaDownloadAndRead => 'Download and read';

  @override
  String get kavitaDownloadDenied =>
      'This account cannot download this file. Check the server download permission.';

  @override
  String kavitaPageStream(int count, String page) {
    return 'Online pages: $count · Server position: $page';
  }

  @override
  String get absEbookDownload => 'Download companion ebook';

  @override
  String get absEbookOpen => 'Open companion ebook';

  @override
  String get absEbookAudio => 'Open audiobook';

  @override
  String get absEbookRepair => 'Local file missing. Download ebook again';

  @override
  String get absEbookAbsent => 'This item has no companion ebook.';

  @override
  String get absEbookUnsupported =>
      'Check the ebook format and file integrity.';

  @override
  String get absEbookDenied => 'Check your account and download permission.';

  @override
  String get absEbookFailed =>
      'Download failed. Check the connection and source, then retry.';

  @override
  String get absSyncTitle => 'Sync playback progress';

  @override
  String get absSyncHelp =>
      'Preview only reads the positions. Confirmation streams the entire audiobook again to verify its contents without saving another copy. Wi-Fi is recommended.';

  @override
  String get absSyncPlaying =>
      'End playback of this book before previewing progress.';

  @override
  String get absSyncUnsupported =>
      'Download the complete book and check that both copies have matching tracks, order and durations.';

  @override
  String get absSyncChoose => 'Positions differ. Choose which one to keep.';

  @override
  String get absSyncEmpty => 'No playback progress yet.';

  @override
  String get absSyncFinished => 'Finished';

  @override
  String get absSyncVerify =>
      'Verification will stream the entire audiobook again.';

  @override
  String get kavitaSyncTitle => 'Sync reading progress';

  @override
  String get kavitaSyncVerify => 'Preview progress';

  @override
  String get kavitaSyncHelp =>
      'Compare both positions, then choose a direction. Nothing syncs automatically. Verification temporarily downloads the original (up to 256 MiB).';

  @override
  String get kavitaSyncRace =>
      'Other clients can still change the server position during confirmation.';

  @override
  String get kavitaSyncLocal => 'This device';

  @override
  String get kavitaSyncRemote => 'Server';

  @override
  String get kavitaSyncNoLocal => 'No saved position';

  @override
  String get kavitaSyncUnread => 'Unread';

  @override
  String get kavitaSyncComplete => 'Completed';

  @override
  String get kavitaSyncUpload => 'Upload device position';

  @override
  String get kavitaSyncAdopt => 'Use server position';

  @override
  String get kavitaSyncUploadConfirm =>
      'Replace the server position with the device position shown above? This may affect other clients.';

  @override
  String get kavitaSyncAdoptConfirm =>
      'Replace this device’s saved position with the server position shown above?';

  @override
  String get kavitaSyncFirst => 'First sync: choose which position to keep.';

  @override
  String get kavitaSyncSame => 'Both positions agree.';

  @override
  String get kavitaSyncLocalChanged =>
      'Only this device has changed since the last sync.';

  @override
  String get kavitaSyncRemoteChanged =>
      'Only the server has changed since the last sync.';

  @override
  String get kavitaSyncConflict =>
      'Both positions changed. Choose which to keep.';

  @override
  String get kavitaSyncPending =>
      'A previous upload was not confirmed. Preview again before choosing a direction; it will not retry automatically.';

  @override
  String get kavitaSyncSuccess => 'Progress synced.';

  @override
  String get kavitaSyncChanged =>
      'The source, original or progress changed. Preview again before confirming.';

  @override
  String get kavitaSyncUnsupported =>
      'This original cannot be mapped safely. Sync currently supports verified single-file CBZ and PDF chapters. EPUB positions remain on this device.';

  @override
  String get kavitaSyncFailure =>
      'Could not verify the result. Saved device progress is retained. Reconnect and preview again; no upload will retry automatically.';

  @override
  String get kavitaSyncBefore => 'Before the last confirmation';

  @override
  String kavitaSyncPage(int page, int total) {
    return 'Page $page of $total';
  }

  @override
  String get kavitaSyncUnbound =>
      'This online position has no verified original baseline. Download the original or use the server position before uploading.';

  @override
  String get mansouMaintenance => 'Install and subscriptions';

  @override
  String get mansouInstalled => 'Installed sources';

  @override
  String get mansouAvailable => 'Available comic sources';

  @override
  String get mansouSubscriptions => 'Subscriptions';

  @override
  String get mansouImportRules => 'Import novel JSON';

  @override
  String get mansouInstall => 'Install';

  @override
  String get mansouInstallVersion => 'Install this version';

  @override
  String get mansouRemoveSources => 'Remove selected sources';

  @override
  String get mansouSelectFiltered => 'Select filtered results';

  @override
  String get mansouAddSubscription => 'Add subscription';

  @override
  String get mansouEditSubscription => 'Edit subscription';

  @override
  String get mansouRemoveSubscription => 'Remove subscription';

  @override
  String get mansouRefreshSubscription => 'Refresh this subscription';

  @override
  String get mansouSubscriptionName => 'Subscription name';

  @override
  String get mansouSubscriptionUrl => 'Subscription URL';

  @override
  String get mansouSubscriptionCdn => 'Script CDN base URL (optional)';

  @override
  String get mansouSubscriptionEnabled => 'Enable subscription';

  @override
  String mansouMaintenanceConfirm(String server, String targets) {
    return 'Server: $server\nTargets:\n$targets';
  }

  @override
  String get mansouInstallWarning =>
      'The plugin runs on this server. Install only sources you trust.';

  @override
  String get mansouRemoteRemoveWarning =>
      'Removes sources from this server and affects other clients. Imported local books and reading positions are retained. Busy downloads or built-in sources may prevent removal.';

  @override
  String get mansouComicSubscriptionRemoveWarning =>
      'Removes this index subscription. Installed plugins remain on the server.';

  @override
  String get mansouNovelSubscriptionRemoveWarning =>
      'Removes this subscription and its rules from the server. Imported local books and positions are retained.';

  @override
  String get mansouNovelRefreshWarning =>
      'Updates this subscription’s server rules. Rules missing from the new index may be removed. Imported local books remain available.';

  @override
  String get mansouMutationUnknown =>
      'The result could not be confirmed. Refresh to check the server before trying again; nothing retries automatically.';

  @override
  String get mansouOperationComplete => 'Server operation completed.';

  @override
  String get mansouMaintenanceLoadFailed =>
      'Could not load current server state. The previous list is retained; refresh before making changes.';

  @override
  String get mansouBuiltinProtected =>
      'Built-in source: disable it instead of removing it.';

  @override
  String get mansouDownloadBusy =>
      'Pause or cancel this source’s server downloads before removal.';

  @override
  String get mansouInvalidOperation =>
      'The server rejected these parameters or this source state.';

  @override
  String get mansouUnsupportedRule =>
      'These rules are not supported by the server.';

  @override
  String get mansouSourceMissing =>
      'This source or subscription no longer exists. Refresh the list.';

  @override
  String mansouImportSummary(int imported, int rejected) {
    return '$imported imported; $rejected rejected.';
  }

  @override
  String get mansouRuleBrowser =>
      'Browser-dependent download rules are unsupported.';

  @override
  String get mansouRuleMissingDownload =>
      'Required download rules are missing.';

  @override
  String get mansouRuleUnsupportedDownload => 'Download rules are unsupported.';

  @override
  String get mansouRulesJson => 'Novel rules JSON (up to 8 MiB)';

  @override
  String get mansouSubscriptionIssue =>
      'This subscription reports an index or rule warning. Preview its sources and refresh explicitly.';

  @override
  String get mansouNoUpdates => 'Already at this version';

  @override
  String mansouVersionDetails(String available, String installed) {
    return 'Available: $available · Installed: $installed';
  }

  @override
  String mansouSourceCount(int count) {
    return '$count sources';
  }

  @override
  String get mansouSourceAccount => 'Source account';

  @override
  String get mansouAccountShared =>
      'This source account is shared on this Mansou server, separate from its API token. Changes affect other clients. Passwords and Cookie values are not saved on this device; the server may store them. Confirm that its sensitive storage is encrypted.';

  @override
  String get mansouSourceLogin => 'Sign in to source';

  @override
  String get mansouSourceLogout => 'Sign out and clear session';

  @override
  String get mansouSourceLoggedIn => 'Signed in to this source';

  @override
  String get mansouSourceLoggedOut => 'Not signed in to this source';

  @override
  String get mansouLoginMethod => 'Sign-in method';

  @override
  String get mansouPasswordLogin => 'Username and password';

  @override
  String get mansouCookieLogin => 'Cookie sign-in';

  @override
  String get mansouLoginUnsupported =>
      'This source provides no usable sign-in method.';

  @override
  String get mansouWebviewUnsupported =>
      'Interactive web sign-in is not supported for this source.';

  @override
  String get mansouAccountFieldRequired => 'This field is required.';

  @override
  String get mansouSourceLoginFailed =>
      'Source sign-in failed. Check your inputs or the source service.';

  @override
  String get mansouAccountStateUnknown =>
      'Source account state is unknown. Refresh before retrying.';

  @override
  String mansouAccountQuota(int used, int limit, int remaining) {
    return 'Today: $used / $limit used, $remaining remaining';
  }

  @override
  String get mansouSourceCookies => 'Cookie management';

  @override
  String get mansouCookieMetadataOnly =>
      'Only Cookie names and domains are shown. Clearing Cookies does not sign out the source account.';

  @override
  String get mansouCookieUrl => 'Website address for these Cookies';

  @override
  String get mansouCookieText => 'Cookie content';

  @override
  String get mansouNoCookies => 'No saved Cookies.';

  @override
  String get mansouImportCookies => 'Import Cookies';

  @override
  String get mansouClearCookies => 'Clear Cookies';

  @override
  String get mansouSourceSettings => 'Source settings';

  @override
  String get mansouResetSettings => 'Restore source defaults';

  @override
  String get mansouRunSetting => 'Run';

  @override
  String get mansouNoSettings => 'This source has no configurable settings.';

  @override
  String get mansouSettingsInvalid =>
      'Source settings validation failed. Check your inputs.';

  @override
  String get mansouSettingExpired =>
      'This confirmation has expired. Run the source action again.';

  @override
  String get mansouAccountRequestFailed => 'Source account request failed.';

  @override
  String get pluginSource => 'Source plugin';

  @override
  String get pluginImport => 'Choose plugin JSON';

  @override
  String get pluginDefinition => 'Plugin definition';

  @override
  String get pluginPermissions => 'Confirm plugin permissions';

  @override
  String get pluginPermissionHelp =>
      'Only install definitions you trust. These servers may receive catalog requests; only the connection server receives its Bearer Token. Scripts and redirects are not supported. Updating requires a newer version of the same plugin.';

  @override
  String get pluginInvalid =>
      'Unable to save plugin. Check the definition, permissions, version and credentials.';

  @override
  String get pluginAuthFailed =>
      'Authentication failed. Edit the connection credentials and retry.';

  @override
  String get davAddress => 'HTTPS directory URL';

  @override
  String get davInvalid =>
      'Enter an HTTPS directory URL without credentials, query or fragment.';

  @override
  String get davHelp =>
      'Use your account and password or app password. Read-only access requires a trusted certificate. Redirects are blocked.';

  @override
  String get davUnavailable =>
      'Connection failed. Check the directory URL, certificate and network.';

  @override
  String get smbShare => 'SMB network share';

  @override
  String get smbHost => 'Server name or IPv4 address';

  @override
  String get smbShareName => 'Share name';

  @override
  String get smbLegacy => 'Use SMB 2.1 signing';

  @override
  String get smbLegacyHelp =>
      'Traffic is signed but not encrypted. Use only on a trusted network.';

  @override
  String get smbEncrypted =>
      'Requires SMB 3 encryption. No automatic downgrade.';

  @override
  String get smbCredentials =>
      'Check the account, password and share permissions.';

  @override
  String get smbUnavailable =>
      'Cannot connect. Check the server, share, network and SMB mode.';

  @override
  String get smbChanged =>
      'The file or share changed. Refresh and check the original before retrying.';

  @override
  String get smbInvalid =>
      'Enter a server and a single share name without a path.';

  @override
  String get smbDuplicate =>
      'This share is already configured. Edit it in Sources.';

  @override
  String get smbEmpty => 'No folders or supported files here.';

  @override
  String get smbSpace => 'Not enough space for the download and library copy.';

  @override
  String get smbImportFailed =>
      'Download or import failed. Check the file and retry.';

  @override
  String get smbReady => 'Available offline in your library';

  @override
  String get smbReenter =>
      'Enter the account and password again to update this share.';
}

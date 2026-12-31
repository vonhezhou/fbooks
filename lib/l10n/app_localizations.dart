import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @epubSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync progress and bookmarks via WebDAV'**
  String get epubSyncTitle;

  /// No description provided for @textSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync progress, bookmarks and highlights'**
  String get textSyncTitle;

  /// No description provided for @highlightPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Highlights share only ranges and colors. Quotes come from this copy of the book. Notes stay on this device.'**
  String get highlightPrivacy;

  /// No description provided for @compareHighlights.
  ///
  /// In en, this message translates to:
  /// **'Compare highlights'**
  String get compareHighlights;

  /// No description provided for @highlightSyncInfo.
  ///
  /// In en, this message translates to:
  /// **'Merging restores highlights that still exist on the other side. Deletions do not sync.'**
  String get highlightSyncInfo;

  /// No description provided for @highlightConflicts.
  ///
  /// In en, this message translates to:
  /// **'Colors differ in {count} ranges. Choose which colors to use for all of them.'**
  String highlightConflicts(int count);

  /// No description provided for @mergeLocalColors.
  ///
  /// In en, this message translates to:
  /// **'Merge using local colors'**
  String get mergeLocalColors;

  /// No description provided for @mergeRemoteColors.
  ///
  /// In en, this message translates to:
  /// **'Merge using remote colors'**
  String get mergeRemoteColors;

  /// No description provided for @mergeHighlights.
  ///
  /// In en, this message translates to:
  /// **'Merge highlights'**
  String get mergeHighlights;

  /// No description provided for @highlightsEqual.
  ///
  /// In en, this message translates to:
  /// **'Highlights match'**
  String get highlightsEqual;

  /// No description provided for @highlightsDone.
  ///
  /// In en, this message translates to:
  /// **'Highlights merged'**
  String get highlightsDone;

  /// No description provided for @highlightsChanged.
  ///
  /// In en, this message translates to:
  /// **'The book or highlights changed. Compare again.'**
  String get highlightsChanged;

  /// No description provided for @highlightsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not confirm the merge. Compare highlights again.'**
  String get highlightsFailed;

  /// No description provided for @highlightsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Could not verify highlights. Check the book version, ranges and duplicate colors for the same range.'**
  String get highlightsInvalid;

  /// No description provided for @syncBookmarkName.
  ///
  /// In en, this message translates to:
  /// **'Chapter {chapter} · Offset {offset}'**
  String syncBookmarkName(int chapter, int offset);

  /// No description provided for @syncCompareBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Compare bookmarks'**
  String get syncCompareBookmarks;

  /// No description provided for @syncMergeBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Merge bookmarks'**
  String get syncMergeBookmarks;

  /// No description provided for @syncBookmarksInfo.
  ///
  /// In en, this message translates to:
  /// **'Only positions are shared. Names stay on this device. Deletions do not sync, so positions on the other device may reappear.'**
  String get syncBookmarksInfo;

  /// No description provided for @syncBookmarksCounts.
  ///
  /// In en, this message translates to:
  /// **'Add {download} positions on this device and {upload} on the server.'**
  String syncBookmarksCounts(int download, int upload);

  /// No description provided for @syncBookmarksEqual.
  ///
  /// In en, this message translates to:
  /// **'Bookmark positions match'**
  String get syncBookmarksEqual;

  /// No description provided for @syncBookmarksDone.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks merged'**
  String get syncBookmarksDone;

  /// No description provided for @syncBookmarksFailed.
  ///
  /// In en, this message translates to:
  /// **'Bookmark merge unconfirmed. Compare again.'**
  String get syncBookmarksFailed;

  /// No description provided for @autoProgress.
  ///
  /// In en, this message translates to:
  /// **'Automatically sync progress for this book'**
  String get autoProgress;

  /// No description provided for @autoProgressInfo.
  ///
  /// In en, this message translates to:
  /// **'Apply remote progress on open and upload on close when there is no conflict. Bookmarks and highlights stay manual. Replacing or forgetting the connection disables automatic sync for all books.'**
  String get autoProgressInfo;

  /// No description provided for @autoProgressChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking WebDAV progress…'**
  String get autoProgressChecking;

  /// No description provided for @autoProgressSkip.
  ///
  /// In en, this message translates to:
  /// **'Read locally this time'**
  String get autoProgressSkip;

  /// No description provided for @autoProgressOffline.
  ///
  /// In en, this message translates to:
  /// **'Progress sync failed. Using the local position.'**
  String get autoProgressOffline;

  /// No description provided for @autoProgressFailed.
  ///
  /// In en, this message translates to:
  /// **'Progress was not uploaded. Compare manually in book details.'**
  String get autoProgressFailed;

  /// No description provided for @autoProgressChanged.
  ///
  /// In en, this message translates to:
  /// **'Remote progress changed. Compare manually in book details.'**
  String get autoProgressChanged;

  /// No description provided for @epubSyncInfo.
  ///
  /// In en, this message translates to:
  /// **'Use a separate HTTPS folder. Manual comparison only reads the selected remote record. Confirm to sync. Book fingerprints identify matching files. Bookmark names stay local. You can save one connection in secure storage after comparing.'**
  String get epubSyncInfo;

  /// No description provided for @epubSyncSave.
  ///
  /// In en, this message translates to:
  /// **'Save connection on this device'**
  String get epubSyncSave;

  /// No description provided for @epubSyncReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace saved connection'**
  String get epubSyncReplace;

  /// No description provided for @epubSyncForget.
  ///
  /// In en, this message translates to:
  /// **'Forget saved connection'**
  String get epubSyncForget;

  /// No description provided for @epubSyncSaved.
  ///
  /// In en, this message translates to:
  /// **'Connection saved on this device'**
  String get epubSyncSaved;

  /// No description provided for @epubSyncStorageError.
  ///
  /// In en, this message translates to:
  /// **'Could not access the saved connection. You can still enter the details manually.'**
  String get epubSyncStorageError;

  /// No description provided for @epubSyncRoot.
  ///
  /// In en, this message translates to:
  /// **'Sync folder URL'**
  String get epubSyncRoot;

  /// No description provided for @epubSyncCompare.
  ///
  /// In en, this message translates to:
  /// **'Compare positions'**
  String get epubSyncCompare;

  /// No description provided for @epubSyncConflict.
  ///
  /// In en, this message translates to:
  /// **'Both positions differ. Choose which one to keep.'**
  String get epubSyncConflict;

  /// No description provided for @epubSyncUpload.
  ///
  /// In en, this message translates to:
  /// **'Keep local and upload'**
  String get epubSyncUpload;

  /// No description provided for @epubSyncDownload.
  ///
  /// In en, this message translates to:
  /// **'Use remote on this device'**
  String get epubSyncDownload;

  /// No description provided for @epubSyncEqual.
  ///
  /// In en, this message translates to:
  /// **'Positions match'**
  String get epubSyncEqual;

  /// No description provided for @epubSyncDone.
  ///
  /// In en, this message translates to:
  /// **'Progress synced'**
  String get epubSyncDone;

  /// No description provided for @epubSyncLocal.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get epubSyncLocal;

  /// No description provided for @epubSyncRemote.
  ///
  /// In en, this message translates to:
  /// **'On WebDAV'**
  String get epubSyncRemote;

  /// No description provided for @epubSyncNone.
  ///
  /// In en, this message translates to:
  /// **'No saved position'**
  String get epubSyncNone;

  /// No description provided for @epubSyncPosition.
  ///
  /// In en, this message translates to:
  /// **'Chapter {chapter} · {percent}% into chapter · offset {start}'**
  String epubSyncPosition(int chapter, int percent, int start);

  /// No description provided for @epubSyncDir.
  ///
  /// In en, this message translates to:
  /// **'Enter a separate HTTPS folder outside your WebDAV file sources.'**
  String get epubSyncDir;

  /// No description provided for @epubSyncAuth.
  ///
  /// In en, this message translates to:
  /// **'Check the account, password and folder permissions.'**
  String get epubSyncAuth;

  /// No description provided for @epubSyncBusy.
  ///
  /// In en, this message translates to:
  /// **'Close the reader or wait for the current sync to finish.'**
  String get epubSyncBusy;

  /// No description provided for @epubSyncChanged.
  ///
  /// In en, this message translates to:
  /// **'The book or position changed. Compare again before continuing.'**
  String get epubSyncChanged;

  /// No description provided for @epubSyncMissing.
  ///
  /// In en, this message translates to:
  /// **'No remote position found. Check the folder or read the book first.'**
  String get epubSyncMissing;

  /// No description provided for @epubSyncInvalid.
  ///
  /// In en, this message translates to:
  /// **'Could not verify the book version, position or ETag. Sync stopped.'**
  String get epubSyncInvalid;

  /// No description provided for @epubSyncSecureConnection.
  ///
  /// In en, this message translates to:
  /// **'Could not establish a secure connection. Check the server address, certificate and device clock.'**
  String get epubSyncSecureConnection;

  /// No description provided for @epubSyncCorrupt.
  ///
  /// In en, this message translates to:
  /// **'The local sync record is damaged. Compare again to rebuild it if both positions match. Otherwise, choose which position to keep.'**
  String get epubSyncCorrupt;

  /// No description provided for @epubSyncRecover.
  ///
  /// In en, this message translates to:
  /// **'Compare again and recover'**
  String get epubSyncRecover;

  /// No description provided for @epubSyncBaseline.
  ///
  /// In en, this message translates to:
  /// **'Could not access the local sync record. Check device storage and compare progress again.'**
  String get epubSyncBaseline;

  /// No description provided for @epubSyncNetwork.
  ///
  /// In en, this message translates to:
  /// **'The connection failed or timed out. Check your network and compare progress again.'**
  String get epubSyncNetwork;

  /// No description provided for @epubSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not confirm sync. Check the WebDAV service and compare progress again.'**
  String get epubSyncFailed;

  /// No description provided for @readerCompatibilityLayout.
  ///
  /// In en, this message translates to:
  /// **'Compatibility layout'**
  String get readerCompatibilityLayout;

  /// No description provided for @readerCompatibilityConversion.
  ///
  /// In en, this message translates to:
  /// **'This book could not be prepared for the new layout. Your original file and reading records are retained. It will be checked again the next time you open it.'**
  String get readerCompatibilityConversion;

  /// No description provided for @readerCompatibilityContent.
  ///
  /// In en, this message translates to:
  /// **'The new layout could not preserve all chapter and link positions. This book keeps its compatible layout and reading records. It will be checked again the next time you open it.'**
  String get readerCompatibilityContent;

  /// No description provided for @readerCompatibilityRecords.
  ///
  /// In en, this message translates to:
  /// **'Some saved reading positions could not be verified. This book keeps its compatible layout and reading records. It will be checked again the next time you open it.'**
  String get readerCompatibilityRecords;

  /// No description provided for @readerCompatibilityAudio.
  ///
  /// In en, this message translates to:
  /// **'Synchronized audio positions could not be verified for the new layout. This book keeps its compatible layout and audio. It will be checked again the next time you open it.'**
  String get readerCompatibilityAudio;

  /// No description provided for @readerCurlRenderer.
  ///
  /// In en, this message translates to:
  /// **'Paper curl renderer'**
  String get readerCurlRenderer;

  /// No description provided for @openingFiles.
  ///
  /// In en, this message translates to:
  /// **'Opening files…'**
  String get openingFiles;

  /// No description provided for @dropPublications.
  ///
  /// In en, this message translates to:
  /// **'Drop book files or a document folder to import'**
  String get dropPublications;

  /// No description provided for @importDocumentFolder.
  ///
  /// In en, this message translates to:
  /// **'Import document folder'**
  String get importDocumentFolder;

  /// The application name displayed in the system window and task switcher.
  ///
  /// In en, this message translates to:
  /// **'fBooks'**
  String get appTitle;

  /// No description provided for @library.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get library;

  /// No description provided for @collections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get collections;

  /// No description provided for @collapseSidebar.
  ///
  /// In en, this message translates to:
  /// **'Collapse sidebar'**
  String get collapseSidebar;

  /// No description provided for @expandSidebar.
  ///
  /// In en, this message translates to:
  /// **'Expand sidebar'**
  String get expandSidebar;

  /// No description provided for @searchPlugins.
  ///
  /// In en, this message translates to:
  /// **'Search plugins'**
  String get searchPlugins;

  /// No description provided for @noPluginsFound.
  ///
  /// In en, this message translates to:
  /// **'No plugins found'**
  String get noPluginsFound;

  /// No description provided for @plugins.
  ///
  /// In en, this message translates to:
  /// **'Plugins'**
  String get plugins;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @minimizeWindow.
  ///
  /// In en, this message translates to:
  /// **'Minimize window'**
  String get minimizeWindow;

  /// No description provided for @maximizeWindow.
  ///
  /// In en, this message translates to:
  /// **'Maximize window'**
  String get maximizeWindow;

  /// No description provided for @restoreWindow.
  ///
  /// In en, this message translates to:
  /// **'Restore window'**
  String get restoreWindow;

  /// No description provided for @closeWindow.
  ///
  /// In en, this message translates to:
  /// **'Close window'**
  String get closeWindow;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @noItems.
  ///
  /// In en, this message translates to:
  /// **'No items yet'**
  String get noItems;

  /// A generic data loading error.
  ///
  /// In en, this message translates to:
  /// **'Unable to load: {error}'**
  String unableToLoad(String error);

  /// The number of books in a library or collection.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No books} =1{1 book} other{{count} books}}'**
  String booksCount(num count);

  /// The number of custom collections.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No custom collections} =1{1 custom collection} other{{count} custom collections}}'**
  String collectionsCount(num count);

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageDescription.
  ///
  /// In en, this message translates to:
  /// **'Follow your device language or choose an app language.'**
  String get languageDescription;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageChineseSimplified.
  ///
  /// In en, this message translates to:
  /// **'Chinese (Simplified)'**
  String get languageChineseSimplified;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @colorMode.
  ///
  /// In en, this message translates to:
  /// **'Color mode'**
  String get colorMode;

  /// No description provided for @colorModeDescription.
  ///
  /// In en, this message translates to:
  /// **'Follow the system or choose a permanent reading environment.'**
  String get colorModeDescription;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @reading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get reading;

  /// No description provided for @localLibrary.
  ///
  /// In en, this message translates to:
  /// **'Local library'**
  String get localLibrary;

  /// No description provided for @comicReadingMode.
  ///
  /// In en, this message translates to:
  /// **'Comic reading mode'**
  String get comicReadingMode;

  /// No description provided for @comicReadingModeDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose direction and page spread from the comic reader toolbar.'**
  String get comicReadingModeDescription;

  /// No description provided for @appDescription.
  ///
  /// In en, this message translates to:
  /// **'A local-first reader for comics and ebooks.'**
  String get appDescription;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @newCollection.
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get newCollection;

  /// No description provided for @yourLists.
  ///
  /// In en, this message translates to:
  /// **'Your lists'**
  String get yourLists;

  /// No description provided for @createdCollections.
  ///
  /// In en, this message translates to:
  /// **'Created collections {count}'**
  String createdCollections(int count);

  /// No description provided for @collectionActions.
  ///
  /// In en, this message translates to:
  /// **'Collection actions'**
  String get collectionActions;

  /// No description provided for @addBooks.
  ///
  /// In en, this message translates to:
  /// **'Add books'**
  String get addBooks;

  /// No description provided for @editCollection.
  ///
  /// In en, this message translates to:
  /// **'Edit collection'**
  String get editCollection;

  /// No description provided for @deleteCollection.
  ///
  /// In en, this message translates to:
  /// **'Delete collection'**
  String get deleteCollection;

  /// No description provided for @collectionName.
  ///
  /// In en, this message translates to:
  /// **'Collection name'**
  String get collectionName;

  /// No description provided for @collectionNameHint.
  ///
  /// In en, this message translates to:
  /// **'Give this collection a name'**
  String get collectionNameHint;

  /// No description provided for @collectionDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get collectionDescription;

  /// No description provided for @collectionDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Optional details about this collection'**
  String get collectionDescriptionHint;

  /// No description provided for @createCollection.
  ///
  /// In en, this message translates to:
  /// **'Create collection'**
  String get createCollection;

  /// No description provided for @saveCollection.
  ///
  /// In en, this message translates to:
  /// **'Save collection'**
  String get saveCollection;

  /// No description provided for @emptyCollectionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your first collection'**
  String get emptyCollectionsTitle;

  /// No description provided for @emptyCollectionsDescription.
  ///
  /// In en, this message translates to:
  /// **'Group books you want to keep together.'**
  String get emptyCollectionsDescription;

  /// No description provided for @emptyCollectionTitle.
  ///
  /// In en, this message translates to:
  /// **'This collection is empty'**
  String get emptyCollectionTitle;

  /// No description provided for @emptyCollectionDescription.
  ///
  /// In en, this message translates to:
  /// **'Add books from your library to start reading.'**
  String get emptyCollectionDescription;

  /// No description provided for @startReading.
  ///
  /// In en, this message translates to:
  /// **'Start reading'**
  String get startReading;

  /// No description provided for @manageBooks.
  ///
  /// In en, this message translates to:
  /// **'Manage books'**
  String get manageBooks;

  /// No description provided for @removeBookFromCollection.
  ///
  /// In en, this message translates to:
  /// **'Remove from collection'**
  String get removeBookFromCollection;

  /// No description provided for @addBookToCollection.
  ///
  /// In en, this message translates to:
  /// **'Add to collection'**
  String get addBookToCollection;

  /// No description provided for @libraryEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your library is empty'**
  String get libraryEmptyTitle;

  /// No description provided for @libraryEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'Import CBZ, EPUB, PDF, TXT, MOBI/KF8, FB2, MP3, M4A or M4B files to start reading or listening.'**
  String get libraryEmptyDescription;

  /// No description provided for @importBooks.
  ///
  /// In en, this message translates to:
  /// **'Import books'**
  String get importBooks;

  /// No description provided for @importingBooks.
  ///
  /// In en, this message translates to:
  /// **'Importing…'**
  String get importingBooks;

  /// No description provided for @searchBooks.
  ///
  /// In en, this message translates to:
  /// **'Search books'**
  String get searchBooks;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @allSources.
  ///
  /// In en, this message translates to:
  /// **'All sources'**
  String get allSources;

  /// No description provided for @localSource.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get localSource;

  /// No description provided for @opdsSource.
  ///
  /// In en, this message translates to:
  /// **'OPDS'**
  String get opdsSource;

  /// No description provided for @allFormats.
  ///
  /// In en, this message translates to:
  /// **'All formats'**
  String get allFormats;

  /// No description provided for @allPublications.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allPublications;

  /// No description provided for @ebookFormat.
  ///
  /// In en, this message translates to:
  /// **'Ebooks'**
  String get ebookFormat;

  /// No description provided for @enterFullScreen.
  ///
  /// In en, this message translates to:
  /// **'Enter full screen'**
  String get enterFullScreen;

  /// No description provided for @exitFullScreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get exitFullScreen;

  /// No description provided for @comicFormat.
  ///
  /// In en, this message translates to:
  /// **'Comic'**
  String get comicFormat;

  /// No description provided for @epubFormat.
  ///
  /// In en, this message translates to:
  /// **'EPUB'**
  String get epubFormat;

  /// No description provided for @textFormat.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get textFormat;

  /// No description provided for @sortByTitleAscending.
  ///
  /// In en, this message translates to:
  /// **'Title: A–Z'**
  String get sortByTitleAscending;

  /// No description provided for @sortByTitleDescending.
  ///
  /// In en, this message translates to:
  /// **'Title: Z–A'**
  String get sortByTitleDescending;

  /// No description provided for @noMatchingBooks.
  ///
  /// In en, this message translates to:
  /// **'No matching books'**
  String get noMatchingBooks;

  /// No description provided for @noMatchingBooksDescription.
  ///
  /// In en, this message translates to:
  /// **'Try changing the search or filters.'**
  String get noMatchingBooksDescription;

  /// No description provided for @libraryActions.
  ///
  /// In en, this message translates to:
  /// **'Library actions'**
  String get libraryActions;

  /// No description provided for @openDetails.
  ///
  /// In en, this message translates to:
  /// **'Open details'**
  String get openDetails;

  /// No description provided for @removeFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Remove from library'**
  String get removeFromLibrary;

  /// No description provided for @openReader.
  ///
  /// In en, this message translates to:
  /// **'Open reader'**
  String get openReader;

  /// The last-reading date label.
  ///
  /// In en, this message translates to:
  /// **'Last read {value}'**
  String lastRead(String value);

  /// No description provided for @notReadYet.
  ///
  /// In en, this message translates to:
  /// **'Not read yet'**
  String get notReadYet;

  /// No description provided for @unknownRoute.
  ///
  /// In en, this message translates to:
  /// **'This page does not exist.'**
  String get unknownRoute;

  /// No description provided for @backToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Back to library'**
  String get backToLibrary;

  /// No description provided for @opdsRetryCatalog.
  ///
  /// In en, this message translates to:
  /// **'Retry catalog'**
  String get opdsRetryCatalog;

  /// No description provided for @opdsCatalogActions.
  ///
  /// In en, this message translates to:
  /// **'Catalog actions'**
  String get opdsCatalogActions;

  /// No description provided for @editCatalog.
  ///
  /// In en, this message translates to:
  /// **'Edit catalog'**
  String get editCatalog;

  /// No description provided for @removeCatalog.
  ///
  /// In en, this message translates to:
  /// **'Remove catalog'**
  String get removeCatalog;

  /// No description provided for @browse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get browse;

  /// No description provided for @editOpdsCatalog.
  ///
  /// In en, this message translates to:
  /// **'Edit OPDS catalog'**
  String get editOpdsCatalog;

  /// No description provided for @catalogName.
  ///
  /// In en, this message translates to:
  /// **'Catalog name'**
  String get catalogName;

  /// No description provided for @catalogUrl.
  ///
  /// In en, this message translates to:
  /// **'Catalog URL'**
  String get catalogUrl;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @validCatalogCredentialsRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid URL and both credentials.'**
  String get validCatalogCredentialsRequired;

  /// No description provided for @removeCatalogTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove catalog?'**
  String get removeCatalogTitle;

  /// Confirmation before deleting an OPDS catalog.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from this device? Its downloaded publications remain in your library.'**
  String removeCatalogDescription(String name);

  /// No description provided for @catalogHasPublications.
  ///
  /// In en, this message translates to:
  /// **'Remove this catalog’s downloaded publications first.'**
  String get catalogHasPublications;

  /// No description provided for @cancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get cancelDownload;

  /// No description provided for @downloadToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Download to library or refresh metadata'**
  String get downloadToLibrary;

  /// Successful OPDS download notification.
  ///
  /// In en, this message translates to:
  /// **'{title} added to the library.'**
  String publicationAddedToLibrary(String title);

  /// No description provided for @downloadCancelled.
  ///
  /// In en, this message translates to:
  /// **'Download cancelled.'**
  String get downloadCancelled;

  /// An OPDS download failure.
  ///
  /// In en, this message translates to:
  /// **'Unable to download publication: {error}'**
  String unableToDownloadPublication(String error);

  /// No description provided for @readingSettings.
  ///
  /// In en, this message translates to:
  /// **'Reading settings'**
  String get readingSettings;

  /// No description provided for @closeSettings.
  ///
  /// In en, this message translates to:
  /// **'Close settings'**
  String get closeSettings;

  /// No description provided for @previousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get previousPage;

  /// No description provided for @nextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get nextPage;

  /// The current page and total comic page count.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String pageProgress(int current, int total);

  /// No description provided for @readingMode.
  ///
  /// In en, this message translates to:
  /// **'Reading mode'**
  String get readingMode;

  /// No description provided for @textPagedMode.
  ///
  /// In en, this message translates to:
  /// **'Horizontal pages'**
  String get textPagedMode;

  /// No description provided for @textScrollMode.
  ///
  /// In en, this message translates to:
  /// **'Continuous scroll'**
  String get textScrollMode;

  /// No description provided for @doublePageSpread.
  ///
  /// In en, this message translates to:
  /// **'Double-page spread'**
  String get doublePageSpread;

  /// No description provided for @doublePageSpreadDescription.
  ///
  /// In en, this message translates to:
  /// **'Show two pages at a time in horizontal modes.'**
  String get doublePageSpreadDescription;

  /// No description provided for @readerEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to read'**
  String get readerEmptyTitle;

  /// No description provided for @readerEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'This publication has no readable content.'**
  String get readerEmptyDescription;

  /// No description provided for @unableToOpenComic.
  ///
  /// In en, this message translates to:
  /// **'Unable to open this comic'**
  String get unableToOpenComic;

  /// A reader loading failure.
  ///
  /// In en, this message translates to:
  /// **'Unable to open this publication.\n{error}'**
  String unableToOpenPublication(String error);

  /// No description provided for @tableOfContents.
  ///
  /// In en, this message translates to:
  /// **'Table of contents'**
  String get tableOfContents;

  /// No description provided for @closeTableOfContents.
  ///
  /// In en, this message translates to:
  /// **'Close table of contents'**
  String get closeTableOfContents;

  /// No description provided for @previousChapter.
  ///
  /// In en, this message translates to:
  /// **'Previous chapter'**
  String get previousChapter;

  /// No description provided for @nextChapter.
  ///
  /// In en, this message translates to:
  /// **'Next chapter'**
  String get nextChapter;

  /// The current chapter and total chapter count.
  ///
  /// In en, this message translates to:
  /// **'Chapter {current} of {total}'**
  String chapterProgress(int current, int total);

  /// A chapter loading failure.
  ///
  /// In en, this message translates to:
  /// **'Unable to load this chapter.\n{error}'**
  String unableToLoadChapter(String error);

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSize;

  /// No description provided for @lineHeight.
  ///
  /// In en, this message translates to:
  /// **'Line height'**
  String get lineHeight;

  /// No description provided for @pageMargins.
  ///
  /// In en, this message translates to:
  /// **'Page margins'**
  String get pageMargins;

  /// No description provided for @readerAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get readerAppearance;

  /// No description provided for @sepia.
  ///
  /// In en, this message translates to:
  /// **'Sepia'**
  String get sepia;

  /// No description provided for @pluginTitle.
  ///
  /// In en, this message translates to:
  /// **'Built-in integrations'**
  String get pluginTitle;

  /// No description provided for @pluginDescription.
  ///
  /// In en, this message translates to:
  /// **'Fbooks keeps its reading sources local-first and built in.'**
  String get pluginDescription;

  /// No description provided for @opdsPluginTitle.
  ///
  /// In en, this message translates to:
  /// **'OPDS catalogs'**
  String get opdsPluginTitle;

  /// No description provided for @opdsPluginDescription.
  ///
  /// In en, this message translates to:
  /// **'Browse compatible catalogs and download readable publications.'**
  String get opdsPluginDescription;

  /// No description provided for @localFilesPluginTitle.
  ///
  /// In en, this message translates to:
  /// **'Local files'**
  String get localFilesPluginTitle;

  /// No description provided for @localFilesPluginDescription.
  ///
  /// In en, this message translates to:
  /// **'Import and read files stored on this device.'**
  String get localFilesPluginDescription;

  /// No description provided for @notFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'This page is not in your library.'**
  String get notFoundTitle;

  /// No description provided for @notFoundDescription.
  ///
  /// In en, this message translates to:
  /// **'Return to your library and choose a book to continue.'**
  String get notFoundDescription;

  /// Description for an unavailable route.
  ///
  /// In en, this message translates to:
  /// **'“{routeName}” is not available. Return to your library and choose a book to continue.'**
  String notFoundRouteDescription(String routeName);

  /// No description provided for @enabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabled;

  /// No description provided for @notAvailable.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get notAvailable;

  /// No description provided for @pluginsDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage local imports and your configured OPDS catalogs.'**
  String get pluginsDescription;

  /// No description provided for @localFilesDescription.
  ///
  /// In en, this message translates to:
  /// **'Import local CBZ, EPUB, PDF, TXT, MOBI/KF8, FB2, MP3, M4A and M4B files, or choose a Markdown/HTML folder and its entry document.'**
  String get localFilesDescription;

  /// The number of books currently in the local library.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No books in your local library} =1{1 book in your local library} other{{count} books in your local library}}'**
  String localLibraryBookCount(num count);

  /// No description provided for @opdsCatalogues.
  ///
  /// In en, this message translates to:
  /// **'OPDS catalogues'**
  String get opdsCatalogues;

  /// No description provided for @opdsCataloguesDescription.
  ///
  /// In en, this message translates to:
  /// **'Browse OPDS 1 and OPDS 2 catalogues and add readable titles to the library.'**
  String get opdsCataloguesDescription;

  /// No description provided for @configureCatalogues.
  ///
  /// In en, this message translates to:
  /// **'Configure catalogues from the Library toolbar'**
  String get configureCatalogues;

  /// No description provided for @thirdPartyExtensions.
  ///
  /// In en, this message translates to:
  /// **'Third-party extensions'**
  String get thirdPartyExtensions;

  /// No description provided for @thirdPartyExtensionsDescription.
  ///
  /// In en, this message translates to:
  /// **'No external extensions are installed. fBooks does not load unreviewed reader code.'**
  String get thirdPartyExtensionsDescription;

  /// No description provided for @thirdPartyExtensionsDetail.
  ///
  /// In en, this message translates to:
  /// **'A plug-in API is deliberately outside the current local-first milestone'**
  String get thirdPartyExtensionsDetail;

  /// No description provided for @localPdfRequired.
  ///
  /// In en, this message translates to:
  /// **'A local PDF file is required.'**
  String get localPdfRequired;

  /// No description provided for @pdfFileMissing.
  ///
  /// In en, this message translates to:
  /// **'The imported PDF file is missing.'**
  String get pdfFileMissing;

  /// An OPDS catalog loading failure.
  ///
  /// In en, this message translates to:
  /// **'Unable to load the OPDS catalog.\\n{error}'**
  String unableToLoadOpdsCatalog(String error);

  /// No description provided for @noAuthorMetadata.
  ///
  /// In en, this message translates to:
  /// **'No author metadata'**
  String get noAuthorMetadata;

  /// No description provided for @usernameOptional.
  ///
  /// In en, this message translates to:
  /// **'Username (optional)'**
  String get usernameOptional;

  /// No description provided for @passwordOptional.
  ///
  /// In en, this message translates to:
  /// **'Password (optional)'**
  String get passwordOptional;

  /// A library loading failure.
  ///
  /// In en, this message translates to:
  /// **'Unable to load the library: {error}'**
  String unableToLoadLibrary(String error);

  /// No description provided for @addLocalPublications.
  ///
  /// In en, this message translates to:
  /// **'Add local publications'**
  String get addLocalPublications;

  /// No description provided for @connectOpdsCatalog.
  ///
  /// In en, this message translates to:
  /// **'Connect OPDS catalog'**
  String get connectOpdsCatalog;

  /// No description provided for @browseOpdsCatalogs.
  ///
  /// In en, this message translates to:
  /// **'Browse OPDS catalogs'**
  String get browseOpdsCatalogs;

  /// No description provided for @connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// No description provided for @validHttpCatalogUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid HTTP(S) catalog URL.'**
  String get validHttpCatalogUrlRequired;

  /// No description provided for @usernameAndPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter both a username and password.'**
  String get usernameAndPasswordRequired;

  /// No description provided for @noOpdsCatalogs.
  ///
  /// In en, this message translates to:
  /// **'No OPDS catalogs connected yet.'**
  String get noOpdsCatalogs;

  /// No description provided for @opdsCatalogs.
  ///
  /// In en, this message translates to:
  /// **'OPDS catalogs'**
  String get opdsCatalogs;

  /// No description provided for @yourLibrary.
  ///
  /// In en, this message translates to:
  /// **'Your library'**
  String get yourLibrary;

  /// No description provided for @libraryWelcome.
  ///
  /// In en, this message translates to:
  /// **'Your library will appear here.'**
  String get libraryWelcome;

  /// No description provided for @libraryWelcomeDescription.
  ///
  /// In en, this message translates to:
  /// **'Start by importing a local publication or connecting an OPDS source.'**
  String get libraryWelcomeDescription;

  /// No description provided for @searchLibrary.
  ///
  /// In en, this message translates to:
  /// **'Search library'**
  String get searchLibrary;

  /// No description provided for @filterSource.
  ///
  /// In en, this message translates to:
  /// **'Filter source'**
  String get filterSource;

  /// No description provided for @filterFormat.
  ///
  /// In en, this message translates to:
  /// **'Filter format'**
  String get filterFormat;

  /// No description provided for @sortPublications.
  ///
  /// In en, this message translates to:
  /// **'Sort publications'**
  String get sortPublications;

  /// No description provided for @noMatchingPublications.
  ///
  /// In en, this message translates to:
  /// **'No matching publications'**
  String get noMatchingPublications;

  /// No description provided for @noMatchingPublicationsDescription.
  ///
  /// In en, this message translates to:
  /// **'Try another title, author, source, or format.'**
  String get noMatchingPublicationsDescription;

  /// No description provided for @publicationDetails.
  ///
  /// In en, this message translates to:
  /// **'Publication details'**
  String get publicationDetails;

  /// No description provided for @collapseCollections.
  ///
  /// In en, this message translates to:
  /// **'Collapse collections'**
  String get collapseCollections;

  /// No description provided for @expandCollections.
  ///
  /// In en, this message translates to:
  /// **'Expand collections'**
  String get expandCollections;

  /// Summary after importing local publications.
  ///
  /// In en, this message translates to:
  /// **'{imported} added, {duplicates} already in library, {unsupported} unsupported.'**
  String importSummary(int imported, int duplicates, int unsupported);

  /// A local import failure.
  ///
  /// In en, this message translates to:
  /// **'Unable to add publications: {error}'**
  String unableToAddPublications(String error);

  /// No description provided for @connectOpds.
  ///
  /// In en, this message translates to:
  /// **'Connect OPDS'**
  String get connectOpds;

  /// No description provided for @resetZoom.
  ///
  /// In en, this message translates to:
  /// **'Reset zoom'**
  String get resetZoom;

  /// No description provided for @readerBackground.
  ///
  /// In en, this message translates to:
  /// **'Reading background'**
  String get readerBackground;

  /// No description provided for @readerBackgroundBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get readerBackgroundBlack;

  /// No description provided for @readerBackgroundGray.
  ///
  /// In en, this message translates to:
  /// **'Gray'**
  String get readerBackgroundGray;

  /// No description provided for @readerBackgroundSepia.
  ///
  /// In en, this message translates to:
  /// **'Sepia'**
  String get readerBackgroundSepia;

  /// No description provided for @readerPageGap.
  ///
  /// In en, this message translates to:
  /// **'Page spacing'**
  String get readerPageGap;

  /// No description provided for @pdfFit.
  ///
  /// In en, this message translates to:
  /// **'Page fit'**
  String get pdfFit;

  /// No description provided for @pdfFitPage.
  ///
  /// In en, this message translates to:
  /// **'Fit page'**
  String get pdfFitPage;

  /// No description provided for @pdfFitWidth.
  ///
  /// In en, this message translates to:
  /// **'Fit width'**
  String get pdfFitWidth;

  /// No description provided for @pdfScrollDirection.
  ///
  /// In en, this message translates to:
  /// **'Scroll direction'**
  String get pdfScrollDirection;

  /// No description provided for @pdfVerticalScroll.
  ///
  /// In en, this message translates to:
  /// **'Vertical'**
  String get pdfVerticalScroll;

  /// No description provided for @pdfHorizontalScroll.
  ///
  /// In en, this message translates to:
  /// **'Horizontal'**
  String get pdfHorizontalScroll;

  /// No description provided for @pdfPageShadow.
  ///
  /// In en, this message translates to:
  /// **'Page shadow'**
  String get pdfPageShadow;

  /// No description provided for @pdfInvertColors.
  ///
  /// In en, this message translates to:
  /// **'Invert page colors'**
  String get pdfInvertColors;

  /// No description provided for @diagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnostics;

  /// No description provided for @logLevel.
  ///
  /// In en, this message translates to:
  /// **'Log level'**
  String get logLevel;

  /// No description provided for @logLevelDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose how much local diagnostic detail to retain.'**
  String get logLevelDescription;

  /// No description provided for @logDebug.
  ///
  /// In en, this message translates to:
  /// **'Debug'**
  String get logDebug;

  /// No description provided for @logInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get logInfo;

  /// No description provided for @logWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get logWarning;

  /// No description provided for @logError.
  ///
  /// In en, this message translates to:
  /// **'Errors only'**
  String get logError;

  /// No description provided for @logDirectory.
  ///
  /// In en, this message translates to:
  /// **'Log directory'**
  String get logDirectory;

  /// No description provided for @logDirectoryDescription.
  ///
  /// In en, this message translates to:
  /// **'Tap to copy the path for local diagnostics.'**
  String get logDirectoryDescription;

  /// No description provided for @logUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Local diagnostics are unavailable for this session.'**
  String get logUnavailable;

  /// No description provided for @logDirectoryCopied.
  ///
  /// In en, this message translates to:
  /// **'Log directory copied.'**
  String get logDirectoryCopied;

  /// No description provided for @doneSelecting.
  ///
  /// In en, this message translates to:
  /// **'Done selecting'**
  String get doneSelecting;

  /// No description provided for @selectBooks.
  ///
  /// In en, this message translates to:
  /// **'Select books'**
  String get selectBooks;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @manageCollections.
  ///
  /// In en, this message translates to:
  /// **'Manage collections'**
  String get manageCollections;

  /// No description provided for @removeSelectedBooks.
  ///
  /// In en, this message translates to:
  /// **'Remove selected books'**
  String get removeSelectedBooks;

  /// No description provided for @sortBooks.
  ///
  /// In en, this message translates to:
  /// **'Sort books'**
  String get sortBooks;

  /// No description provided for @sortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get sortTitle;

  /// No description provided for @sortAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get sortAuthor;

  /// No description provided for @sortAdded.
  ///
  /// In en, this message translates to:
  /// **'Added time'**
  String get sortAdded;

  /// No description provided for @ascending.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get ascending;

  /// No description provided for @descending.
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get descending;

  /// No description provided for @showList.
  ///
  /// In en, this message translates to:
  /// **'Show list'**
  String get showList;

  /// No description provided for @showCards.
  ///
  /// In en, this message translates to:
  /// **'Show cards'**
  String get showCards;

  /// No description provided for @removeFromCollection.
  ///
  /// In en, this message translates to:
  /// **'Remove from this collection'**
  String get removeFromCollection;

  /// No description provided for @systemCollection.
  ///
  /// In en, this message translates to:
  /// **'SYSTEM COLLECTION'**
  String get systemCollection;

  /// No description provided for @customCollection.
  ///
  /// In en, this message translates to:
  /// **'COLLECTION'**
  String get customCollection;

  /// No description provided for @makeCollection.
  ///
  /// In en, this message translates to:
  /// **'Make a collection'**
  String get makeCollection;

  /// No description provided for @makeCollectionDescription.
  ///
  /// In en, this message translates to:
  /// **'Group books you want to revisit, share, or read next.'**
  String get makeCollectionDescription;

  /// No description provided for @noCollectionBooks.
  ///
  /// In en, this message translates to:
  /// **'No books here yet'**
  String get noCollectionBooks;

  /// No description provided for @noCollectionBooksDescription.
  ///
  /// In en, this message translates to:
  /// **'Add publications from your library to begin.'**
  String get noCollectionBooksDescription;

  /// No description provided for @deleteCollectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete collection?'**
  String get deleteCollectionTitle;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @optionalDescription.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get optionalDescription;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @editBooks.
  ///
  /// In en, this message translates to:
  /// **'Edit books'**
  String get editBooks;

  /// No description provided for @importBookFirst.
  ///
  /// In en, this message translates to:
  /// **'Import a book into the library first.'**
  String get importBookFirst;

  /// No description provided for @removeSelectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove selected books?'**
  String get removeSelectedTitle;

  /// No description provided for @sourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get sourceLabel;

  /// No description provided for @formatLabel.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get formatLabel;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @filterAndSort.
  ///
  /// In en, this message translates to:
  /// **'Filter and sort'**
  String get filterAndSort;

  /// No description provided for @bookActions.
  ///
  /// In en, this message translates to:
  /// **'Book actions'**
  String get bookActions;

  /// No description provided for @openContinue.
  ///
  /// In en, this message translates to:
  /// **'Open / continue reading'**
  String get openContinue;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @toggleFavorite.
  ///
  /// In en, this message translates to:
  /// **'Toggle favorite'**
  String get toggleFavorite;

  /// No description provided for @toggleReadLater.
  ///
  /// In en, this message translates to:
  /// **'Toggle Read later'**
  String get toggleReadLater;

  /// No description provided for @toggleFinished.
  ///
  /// In en, this message translates to:
  /// **'Toggle finished'**
  String get toggleFinished;

  /// No description provided for @repairLocalFile.
  ///
  /// In en, this message translates to:
  /// **'Repair local file'**
  String get repairLocalFile;

  /// No description provided for @published.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get published;

  /// No description provided for @readingProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'Reading progress'**
  String get readingProgressLabel;

  /// No description provided for @lastOpened.
  ///
  /// In en, this message translates to:
  /// **'Last opened'**
  String get lastOpened;

  /// No description provided for @addedToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Added to library'**
  String get addedToLibrary;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @noTags.
  ///
  /// In en, this message translates to:
  /// **'No tags'**
  String get noTags;

  /// No description provided for @descriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'DESCRIPTION'**
  String get descriptionLabel;

  /// No description provided for @aboutBook.
  ///
  /// In en, this message translates to:
  /// **'ABOUT'**
  String get aboutBook;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @unavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable;

  /// No description provided for @removePublicationTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove from library?'**
  String get removePublicationTitle;

  /// No description provided for @removeKeepDownload.
  ///
  /// In en, this message translates to:
  /// **'Remove and keep download'**
  String get removeKeepDownload;

  /// No description provided for @removeDeleteDownload.
  ///
  /// In en, this message translates to:
  /// **'Remove and delete download'**
  String get removeDeleteDownload;

  /// No description provided for @cbzComic.
  ///
  /// In en, this message translates to:
  /// **'CBZ comic'**
  String get cbzComic;

  /// No description provided for @comicDirectory.
  ///
  /// In en, this message translates to:
  /// **'Comic directory'**
  String get comicDirectory;

  /// No description provided for @epubEbook.
  ///
  /// In en, this message translates to:
  /// **'EPUB ebook'**
  String get epubEbook;

  /// No description provided for @pdfDocument.
  ///
  /// In en, this message translates to:
  /// **'PDF document'**
  String get pdfDocument;

  /// No description provided for @plainText.
  ///
  /// In en, this message translates to:
  /// **'Plain text'**
  String get plainText;

  /// No description provided for @totalPages.
  ///
  /// In en, this message translates to:
  /// **'Total pages'**
  String get totalPages;

  /// No description provided for @chaptersLabel.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get chaptersLabel;

  /// No description provided for @lengthLabel.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get lengthLabel;

  /// No description provided for @savedReadingPosition.
  ///
  /// In en, this message translates to:
  /// **'Saved reading position'**
  String get savedReadingPosition;

  /// No description provided for @notOpenedYet.
  ///
  /// In en, this message translates to:
  /// **'Not opened yet'**
  String get notOpenedYet;

  /// No description provided for @neverOpened.
  ///
  /// In en, this message translates to:
  /// **'Never opened'**
  String get neverOpened;

  /// No description provided for @singlePage.
  ///
  /// In en, this message translates to:
  /// **'Single page'**
  String get singlePage;

  /// No description provided for @doublePage.
  ///
  /// In en, this message translates to:
  /// **'Double page'**
  String get doublePage;

  /// No description provided for @endOfBook.
  ///
  /// In en, this message translates to:
  /// **'You have reached the end of the book'**
  String get endOfBook;

  /// No description provided for @estimatedPageProgress.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of about {total}'**
  String estimatedPageProgress(int current, int total);

  /// No description provided for @unableToLoadCollections.
  ///
  /// In en, this message translates to:
  /// **'Unable to load collections: {error}'**
  String unableToLoadCollections(String error);

  /// No description provided for @unableToLoadCollection.
  ///
  /// In en, this message translates to:
  /// **'Unable to load this collection: {error}'**
  String unableToLoadCollection(String error);

  /// No description provided for @collectionBooksCreated.
  ///
  /// In en, this message translates to:
  /// **'{count} books · Created {date}'**
  String collectionBooksCreated(int count, String date);

  /// No description provided for @deleteCollectionDescription.
  ///
  /// In en, this message translates to:
  /// **'“{name}” will be removed. Your books will stay in the library.'**
  String deleteCollectionDescription(String name);

  /// No description provided for @selectedBooksRemoval.
  ///
  /// In en, this message translates to:
  /// **'{count} books will be removed from the library.'**
  String selectedBooksRemoval(int count);

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @bookAdded.
  ///
  /// In en, this message translates to:
  /// **'Added “{title}”.'**
  String bookAdded(String title);

  /// No description provided for @fileRepaired.
  ///
  /// In en, this message translates to:
  /// **'“{title}” now uses the selected file.'**
  String fileRepaired(String title);

  /// No description provided for @unableToRepairFile.
  ///
  /// In en, this message translates to:
  /// **'Unable to repair local file: {error}'**
  String unableToRepairFile(String error);

  /// No description provided for @removeLocalDescription.
  ///
  /// In en, this message translates to:
  /// **'“{title}” will be removed from fBooks, all collections, and saved reading progress. Its original local file will stay on your device.'**
  String removeLocalDescription(String title);

  /// No description provided for @removeDownloadDescription.
  ///
  /// In en, this message translates to:
  /// **'“{title}” will be removed from fBooks, all collections, and saved reading progress. Choose whether to keep its downloaded file.'**
  String removeDownloadDescription(String title);

  /// No description provided for @publicationRemoved.
  ///
  /// In en, this message translates to:
  /// **'“{title}” was removed from the library.'**
  String publicationRemoved(String title);

  /// No description provided for @publicationRemovedFileRetained.
  ///
  /// In en, this message translates to:
  /// **'“{title}” was removed, but its downloaded file could not be deleted.'**
  String publicationRemovedFileRetained(String title);

  /// No description provided for @unableToRemovePublication.
  ///
  /// In en, this message translates to:
  /// **'Unable to remove publication: {error}'**
  String unableToRemovePublication(String error);

  /// No description provided for @pagesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pages'**
  String pagesCount(int count);

  /// No description provided for @chaptersCount.
  ///
  /// In en, this message translates to:
  /// **'{count} chapters'**
  String chaptersCount(int count);

  /// No description provided for @pageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String pageNumber(int page);

  /// No description provided for @chapterNumber.
  ///
  /// In en, this message translates to:
  /// **'Chapter {chapter}'**
  String chapterNumber(int chapter);

  /// No description provided for @resumePageNumber.
  ///
  /// In en, this message translates to:
  /// **'Resume at page {page}'**
  String resumePageNumber(int page);

  /// No description provided for @resumeChapterNumber.
  ///
  /// In en, this message translates to:
  /// **'Resume at chapter {chapter}'**
  String resumeChapterNumber(int chapter);

  /// No description provided for @pageOfTotal.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String pageOfTotal(int current, int total);

  /// No description provided for @chapterOfTotal.
  ///
  /// In en, this message translates to:
  /// **'Chapter {current} of {total}'**
  String chapterOfTotal(int current, int total);

  /// No description provided for @readLaterCollection.
  ///
  /// In en, this message translates to:
  /// **'Read later'**
  String get readLaterCollection;

  /// No description provided for @favoritesCollection.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favoritesCollection;

  /// No description provided for @finishedCollection.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get finishedCollection;

  /// No description provided for @continueReading.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get continueReading;

  /// No description provided for @unknownAuthor.
  ///
  /// In en, this message translates to:
  /// **'Unknown author'**
  String get unknownAuthor;

  /// No description provided for @comicLeftToRight.
  ///
  /// In en, this message translates to:
  /// **'Left to right'**
  String get comicLeftToRight;

  /// No description provided for @comicRightToLeft.
  ///
  /// In en, this message translates to:
  /// **'Right to left'**
  String get comicRightToLeft;

  /// No description provided for @comicVerticalScroll.
  ///
  /// In en, this message translates to:
  /// **'Vertical scroll'**
  String get comicVerticalScroll;

  /// No description provided for @comicDoublePageHorizontalOnly.
  ///
  /// In en, this message translates to:
  /// **'Available in horizontal reading modes.'**
  String get comicDoublePageHorizontalOnly;

  /// No description provided for @comicArchiveFileNameEncoding.
  ///
  /// In en, this message translates to:
  /// **'Archive file name encoding'**
  String get comicArchiveFileNameEncoding;

  /// No description provided for @comicEncodingAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get comicEncodingAutomatic;

  /// No description provided for @comicEncodingEucKrUnavailable.
  ///
  /// In en, this message translates to:
  /// **'EUC-KR (unavailable)'**
  String get comicEncodingEucKrUnavailable;

  /// No description provided for @comicEncodingCp737Greek.
  ///
  /// In en, this message translates to:
  /// **'CP737 (Greek)'**
  String get comicEncodingCp737Greek;

  /// No description provided for @showTimeInFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Show time in fullscreen'**
  String get showTimeInFullscreen;

  /// No description provided for @viewLocalLibrary.
  ///
  /// In en, this message translates to:
  /// **'View local books'**
  String get viewLocalLibrary;

  /// No description provided for @catalogListLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load configured catalogs.'**
  String get catalogListLoadFailed;

  /// No description provided for @catalogSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to update the catalog. Please retry.'**
  String get catalogSaveFailed;

  /// No description provided for @catalogCredentialsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load credentials. Retry before editing.'**
  String get catalogCredentialsLoadFailed;

  /// No description provided for @catalogAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'This catalog is already configured. Edit the existing entry.'**
  String get catalogAlreadyExists;

  /// No description provided for @catalogConnectionSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Connection succeeded'**
  String get catalogConnectionSucceeded;

  /// No description provided for @testCatalogConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get testCatalogConnection;

  /// No description provided for @currentReadingPosition.
  ///
  /// In en, this message translates to:
  /// **'Current position · {position}'**
  String currentReadingPosition(String position);

  /// No description provided for @mansouDescription.
  ///
  /// In en, this message translates to:
  /// **'Connect a Mansou server and import completed comic and novel downloads.'**
  String get mansouDescription;

  /// No description provided for @mansouAddServer.
  ///
  /// In en, this message translates to:
  /// **'Add Mansou server'**
  String get mansouAddServer;

  /// No description provided for @mansouEditServer.
  ///
  /// In en, this message translates to:
  /// **'Edit server'**
  String get mansouEditServer;

  /// No description provided for @mansouRemoveServer.
  ///
  /// In en, this message translates to:
  /// **'Remove server'**
  String get mansouRemoveServer;

  /// No description provided for @mansouServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get mansouServerUrl;

  /// No description provided for @mansouApiToken.
  ///
  /// In en, this message translates to:
  /// **'API Token (optional)'**
  String get mansouApiToken;

  /// No description provided for @mansouTokenHelp.
  ///
  /// In en, this message translates to:
  /// **'Create an API Token in Mansou account settings. Leave blank for servers using AUTH_MODE=none.'**
  String get mansouTokenHelp;

  /// No description provided for @mansouNoServers.
  ///
  /// In en, this message translates to:
  /// **'No Mansou servers configured.'**
  String get mansouNoServers;

  /// No description provided for @mansouDuplicateServer.
  ///
  /// In en, this message translates to:
  /// **'This Mansou server is already configured.'**
  String get mansouDuplicateServer;

  /// No description provided for @mansouInvalidServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter an HTTP(S) server URL without credentials, a query, or a fragment.'**
  String get mansouInvalidServerUrl;

  /// No description provided for @mansouServerHasBooks.
  ///
  /// In en, this message translates to:
  /// **'Remove this server’s imported books from the library before removing the server.'**
  String get mansouServerHasBooks;

  /// No description provided for @mansouAuthenticationFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed. Check the API Token and its expiry.'**
  String get mansouAuthenticationFailed;

  /// No description provided for @mansouRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Mansou request failed. Check the connection and server version, then retry.'**
  String get mansouRequestFailed;

  /// No description provided for @mansouCompletedDownloads.
  ///
  /// In en, this message translates to:
  /// **'Completed downloads'**
  String get mansouCompletedDownloads;

  /// No description provided for @mansouNoDownloads.
  ///
  /// In en, this message translates to:
  /// **'No completed downloads. Finish a comic or novel download in Mansou, then refresh.'**
  String get mansouNoDownloads;

  /// No description provided for @mansouViewBook.
  ///
  /// In en, this message translates to:
  /// **'View imported book'**
  String get mansouViewBook;

  /// No description provided for @mansouImportFormat.
  ///
  /// In en, this message translates to:
  /// **'Import {format}'**
  String mansouImportFormat(String format);

  /// No description provided for @mansouServersLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load configured Mansou servers. Tap to retry.'**
  String get mansouServersLoadFailed;

  /// No description provided for @readerHorizontalScroll.
  ///
  /// In en, this message translates to:
  /// **'Horizontal scroll'**
  String get readerHorizontalScroll;

  /// No description provided for @readerVerticalScroll.
  ///
  /// In en, this message translates to:
  /// **'Vertical scroll'**
  String get readerVerticalScroll;

  /// No description provided for @readerPaperCurl.
  ///
  /// In en, this message translates to:
  /// **'Page curl'**
  String get readerPaperCurl;

  /// No description provided for @readerReadingDirection.
  ///
  /// In en, this message translates to:
  /// **'Reading direction'**
  String get readerReadingDirection;

  /// No description provided for @sourcesTitle.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get sourcesTitle;

  /// No description provided for @sourceName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sourceName;

  /// No description provided for @addSource.
  ///
  /// In en, this message translates to:
  /// **'Add source'**
  String get addSource;

  /// No description provided for @searchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchTitle;

  /// No description provided for @searchHistory.
  ///
  /// In en, this message translates to:
  /// **'Search history'**
  String get searchHistory;

  /// No description provided for @clearSearchHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear search history'**
  String get clearSearchHistory;

  /// No description provided for @searchHistoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Search history could not be loaded. Please retry.'**
  String get searchHistoryLoadFailed;

  /// No description provided for @searchHistorySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Search history could not be updated. Please retry.'**
  String get searchHistorySaveFailed;

  /// No description provided for @searchScope.
  ///
  /// In en, this message translates to:
  /// **'Search scope'**
  String get searchScope;

  /// No description provided for @searchAllSources.
  ///
  /// In en, this message translates to:
  /// **'Library and all sources'**
  String get searchAllSources;

  /// No description provided for @searchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Search titles or authors'**
  String get searchPrompt;

  /// No description provided for @searchSubmit.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchSubmit;

  /// No description provided for @searchStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get searchStop;

  /// No description provided for @searchMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get searchMore;

  /// No description provided for @sourceBrowseOnly.
  ///
  /// In en, this message translates to:
  /// **'Browse only'**
  String get sourceBrowseOnly;

  /// No description provided for @sourceSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'This source could not be loaded. Retry to continue.'**
  String get sourceSearchFailed;

  /// No description provided for @sourceNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching publications'**
  String get sourceNoResults;

  /// No description provided for @sourceAddHelp.
  ///
  /// In en, this message translates to:
  /// **'Add a catalog, book server or network folder'**
  String get sourceAddHelp;

  /// No description provided for @sourceLocal.
  ///
  /// In en, this message translates to:
  /// **'Local files'**
  String get sourceLocal;

  /// No description provided for @sourceManage.
  ///
  /// In en, this message translates to:
  /// **'Manage source'**
  String get sourceManage;

  /// No description provided for @remoteComicUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Online reading is unavailable for this comic. Check the connection or download it to your device.'**
  String get remoteComicUnavailable;

  /// No description provided for @onlineRead.
  ///
  /// In en, this message translates to:
  /// **'Read online'**
  String get onlineRead;

  /// No description provided for @addToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Add to library'**
  String get addToLibrary;

  /// No description provided for @downloadToDevice.
  ///
  /// In en, this message translates to:
  /// **'Download to device'**
  String get downloadToDevice;

  /// No description provided for @serverDownload.
  ///
  /// In en, this message translates to:
  /// **'Server download'**
  String get serverDownload;

  /// No description provided for @sourceDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get sourceDownloads;

  /// No description provided for @sourceChapters.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get sourceChapters;

  /// No description provided for @sourceOnlineAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available online'**
  String get sourceOnlineAvailable;

  /// No description provided for @sourceDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get sourceDownloaded;

  /// No description provided for @sourceNotDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Not downloaded'**
  String get sourceNotDownloaded;

  /// No description provided for @sourceChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose source'**
  String get sourceChoose;

  /// No description provided for @sourceAllTypes.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get sourceAllTypes;

  /// No description provided for @sourceComics.
  ///
  /// In en, this message translates to:
  /// **'Comics'**
  String get sourceComics;

  /// No description provided for @sourceBooks.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get sourceBooks;

  /// No description provided for @sourceRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not remove this source. Library items may still reference it.'**
  String get sourceRemoveFailed;

  /// No description provided for @sourceConnectionTest.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get sourceConnectionTest;

  /// No description provided for @sourceCancelSearch.
  ///
  /// In en, this message translates to:
  /// **'Search stopped. Received results remain available.'**
  String get sourceCancelSearch;

  /// No description provided for @sourcePending.
  ///
  /// In en, this message translates to:
  /// **'Searching…'**
  String get sourcePending;

  /// No description provided for @sourceSearchDone.
  ///
  /// In en, this message translates to:
  /// **'Search complete'**
  String get sourceSearchDone;

  /// No description provided for @sourceOpenLibrary.
  ///
  /// In en, this message translates to:
  /// **'View library item'**
  String get sourceOpenLibrary;

  /// No description provided for @searchSources.
  ///
  /// In en, this message translates to:
  /// **'Search sources'**
  String get searchSources;

  /// No description provided for @serverTaskQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued on server'**
  String get serverTaskQueued;

  /// No description provided for @serverTaskRunning.
  ///
  /// In en, this message translates to:
  /// **'Downloading on server'**
  String get serverTaskRunning;

  /// No description provided for @serverTaskPaused.
  ///
  /// In en, this message translates to:
  /// **'Server download paused'**
  String get serverTaskPaused;

  /// No description provided for @serverTaskCompleted.
  ///
  /// In en, this message translates to:
  /// **'Server download complete'**
  String get serverTaskCompleted;

  /// No description provided for @serverTaskFailed.
  ///
  /// In en, this message translates to:
  /// **'Server download failed'**
  String get serverTaskFailed;

  /// No description provided for @serverTaskCancelled.
  ///
  /// In en, this message translates to:
  /// **'Server download cancelled'**
  String get serverTaskCancelled;

  /// No description provided for @serverTaskPause.
  ///
  /// In en, this message translates to:
  /// **'Pause server download'**
  String get serverTaskPause;

  /// No description provided for @serverTaskResume.
  ///
  /// In en, this message translates to:
  /// **'Resume server download'**
  String get serverTaskResume;

  /// No description provided for @serverTaskCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel server download'**
  String get serverTaskCancel;

  /// No description provided for @readingPositionSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save your reading position. Please retry.'**
  String get readingPositionSaveFailed;

  /// No description provided for @mansouSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the Mansou server. Please retry.'**
  String get mansouSaveFailed;

  /// No description provided for @credentialStorageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'System credential storage could not be accessed. Please retry.'**
  String get credentialStorageUnavailable;

  /// No description provided for @readingPositionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The saved reading position could not be restored. This chapter is shown from the beginning. Continuing will save a new position.'**
  String get readingPositionUnavailable;

  /// No description provided for @comicReadingPositionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The saved page could not be uniquely located. The beginning is shown. Continuing will save a new position.'**
  String get comicReadingPositionUnavailable;

  /// No description provided for @searchInBook.
  ///
  /// In en, this message translates to:
  /// **'Search in book'**
  String get searchInBook;

  /// No description provided for @bookSearchCount.
  ///
  /// In en, this message translates to:
  /// **'{count} matches'**
  String bookSearchCount(int count);

  /// No description provided for @bookSearchLimited.
  ///
  /// In en, this message translates to:
  /// **'Showing the first {count} matches. Refine your search for more specific results.'**
  String bookSearchLimited(int count);

  /// No description provided for @bookSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed. Tap to retry.'**
  String get bookSearchFailed;

  /// No description provided for @bookSearchStopped.
  ///
  /// In en, this message translates to:
  /// **'Search stopped'**
  String get bookSearchStopped;

  /// No description provided for @bookSearchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matches found'**
  String get bookSearchNoResults;

  /// No description provided for @bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get bookmarks;

  /// No description provided for @addBookmark.
  ///
  /// In en, this message translates to:
  /// **'Add bookmark'**
  String get addBookmark;

  /// No description provided for @renameBookmark.
  ///
  /// In en, this message translates to:
  /// **'Rename bookmark'**
  String get renameBookmark;

  /// No description provided for @bookmarkName.
  ///
  /// In en, this message translates to:
  /// **'Bookmark name'**
  String get bookmarkName;

  /// No description provided for @bookmarkNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a bookmark name'**
  String get bookmarkNameRequired;

  /// No description provided for @noBookmarks.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet'**
  String get noBookmarks;

  /// No description provided for @bookmarksLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load bookmarks. Tap to retry.'**
  String get bookmarksLoadFailed;

  /// No description provided for @bookmarkWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update bookmarks. Please retry.'**
  String get bookmarkWriteFailed;

  /// No description provided for @bookmarkPositionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Wait until the current reading position is available.'**
  String get bookmarkPositionUnavailable;

  /// No description provided for @footnote.
  ///
  /// In en, this message translates to:
  /// **'Footnote'**
  String get footnote;

  /// No description provided for @showFootnoteInText.
  ///
  /// In en, this message translates to:
  /// **'Show in text'**
  String get showFootnoteInText;

  /// No description provided for @returnToReference.
  ///
  /// In en, this message translates to:
  /// **'Return to reference'**
  String get returnToReference;

  /// No description provided for @openFootnoteTarget.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get openFootnoteTarget;

  /// No description provided for @readingLinkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This link could not be resolved. Your reading position has been kept.'**
  String get readingLinkUnavailable;

  /// No description provided for @annotations.
  ///
  /// In en, this message translates to:
  /// **'Annotations'**
  String get annotations;

  /// Look up the selected term in the offline system dictionary.
  ///
  /// In en, this message translates to:
  /// **'Look Up'**
  String get lookupSelection;

  /// No description provided for @dictionaryNoResult.
  ///
  /// In en, this message translates to:
  /// **'No definition found. Check your installed dictionaries.'**
  String get dictionaryNoResult;

  /// No description provided for @dictionaryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The system dictionary is unavailable.'**
  String get dictionaryUnavailable;

  /// No description provided for @dictionaryShortSelection.
  ///
  /// In en, this message translates to:
  /// **'Select a word or phrase of up to 64 characters.'**
  String get dictionaryShortSelection;

  /// No description provided for @highlightSelection.
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get highlightSelection;

  /// No description provided for @addNote.
  ///
  /// In en, this message translates to:
  /// **'Add note'**
  String get addNote;

  /// No description provided for @annotationNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get annotationNote;

  /// No description provided for @noAnnotations.
  ///
  /// In en, this message translates to:
  /// **'No annotations yet'**
  String get noAnnotations;

  /// No description provided for @annotationsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load annotations. Tap to retry.'**
  String get annotationsLoadFailed;

  /// No description provided for @annotationWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the annotation. Please retry.'**
  String get annotationWriteFailed;

  /// No description provided for @pairedNavigationEnable.
  ///
  /// In en, this message translates to:
  /// **'Link reading positions'**
  String get pairedNavigationEnable;

  /// No description provided for @pairedNavigationDisable.
  ///
  /// In en, this message translates to:
  /// **'Unlink reading positions'**
  String get pairedNavigationDisable;

  /// No description provided for @pairedNavigationFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to follow the other book. Try linking again.'**
  String get pairedNavigationFailed;

  /// No description provided for @pdfSelectText.
  ///
  /// In en, this message translates to:
  /// **'Select text'**
  String get pdfSelectText;

  /// No description provided for @pdfFinishSelection.
  ///
  /// In en, this message translates to:
  /// **'Finish selecting text'**
  String get pdfFinishSelection;

  /// No description provided for @epubSelectText.
  ///
  /// In en, this message translates to:
  /// **'Select text in the chapter before adding an annotation.'**
  String get epubSelectText;

  /// No description provided for @epubHighlightsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Some highlights cannot be shown in the original layout. You can still view and edit them in Annotations.'**
  String get epubHighlightsUnavailable;

  /// No description provided for @selectionPositionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This selection cannot be mapped to a stable text range.'**
  String get selectionPositionUnavailable;

  /// No description provided for @highlightYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get highlightYellow;

  /// No description provided for @highlightGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get highlightGreen;

  /// No description provided for @highlightBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get highlightBlue;

  /// No description provided for @highlightPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get highlightPink;

  /// No description provided for @readingActions.
  ///
  /// In en, this message translates to:
  /// **'Reading actions'**
  String get readingActions;

  /// No description provided for @exportAnnotations.
  ///
  /// In en, this message translates to:
  /// **'Export filtered annotations'**
  String get exportAnnotations;

  /// No description provided for @annotationsExported.
  ///
  /// In en, this message translates to:
  /// **'Annotations exported'**
  String get annotationsExported;

  /// No description provided for @annotationExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export annotations. Please retry.'**
  String get annotationExportFailed;

  /// No description provided for @allAnnotationColors.
  ///
  /// In en, this message translates to:
  /// **'All colors'**
  String get allAnnotationColors;

  /// No description provided for @notesOnly.
  ///
  /// In en, this message translates to:
  /// **'With notes'**
  String get notesOnly;

  /// No description provided for @noMatchingAnnotations.
  ///
  /// In en, this message translates to:
  /// **'No annotations match these filters'**
  String get noMatchingAnnotations;

  /// No description provided for @readerFont.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get readerFont;

  /// No description provided for @readerFallbackFont.
  ///
  /// In en, this message translates to:
  /// **'Fallback font for missing glyphs'**
  String get readerFallbackFont;

  /// No description provided for @readerFontSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get readerFontSystem;

  /// No description provided for @readerFontSerif.
  ///
  /// In en, this message translates to:
  /// **'Serif'**
  String get readerFontSerif;

  /// No description provided for @readerFontMono.
  ///
  /// In en, this message translates to:
  /// **'Monospaced'**
  String get readerFontMono;

  /// No description provided for @readerFontImport.
  ///
  /// In en, this message translates to:
  /// **'Import TTF / OTF'**
  String get readerFontImport;

  /// No description provided for @readerFontImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Font import failed. Choose a valid TTF or OTF file up to 40 MiB and retry.'**
  String get readerFontImportFailed;

  /// No description provided for @readerFontsRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not load fonts. Tap to retry.'**
  String get readerFontsRetry;

  /// No description provided for @readerFontUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get readerFontUnavailable;

  /// No description provided for @readerFontFallbackNotice.
  ///
  /// In en, this message translates to:
  /// **'The selected font is unavailable. System fallback is being used.'**
  String get readerFontFallbackNotice;

  /// No description provided for @readerPreferencesRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not load reading preferences. Tap to retry.'**
  String get readerPreferencesRetry;

  /// No description provided for @readerBookOnly.
  ///
  /// In en, this message translates to:
  /// **'Settings for this book only'**
  String get readerBookOnly;

  /// No description provided for @readerBookOverrideHint.
  ///
  /// In en, this message translates to:
  /// **'This book uses independent settings. Turn off to restore current global defaults.'**
  String get readerBookOverrideHint;

  /// No description provided for @readerGlobalHint.
  ///
  /// In en, this message translates to:
  /// **'Changes update the global defaults for books using inherited settings.'**
  String get readerGlobalHint;

  /// No description provided for @readerParagraphSpacing.
  ///
  /// In en, this message translates to:
  /// **'Paragraph spacing'**
  String get readerParagraphSpacing;

  /// No description provided for @readerFirstLineIndent.
  ///
  /// In en, this message translates to:
  /// **'First-line indent (characters)'**
  String get readerFirstLineIndent;

  /// No description provided for @readerLetterSpacing.
  ///
  /// In en, this message translates to:
  /// **'Letter spacing'**
  String get readerLetterSpacing;

  /// No description provided for @readerTopMargin.
  ///
  /// In en, this message translates to:
  /// **'Top margin'**
  String get readerTopMargin;

  /// No description provided for @readerBottomMargin.
  ///
  /// In en, this message translates to:
  /// **'Bottom margin'**
  String get readerBottomMargin;

  /// No description provided for @readerAlignment.
  ///
  /// In en, this message translates to:
  /// **'Alignment'**
  String get readerAlignment;

  /// No description provided for @readerAlignStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get readerAlignStart;

  /// No description provided for @readerAlignJustify.
  ///
  /// In en, this message translates to:
  /// **'Justified'**
  String get readerAlignJustify;

  /// No description provided for @readerAlignCenter.
  ///
  /// In en, this message translates to:
  /// **'Centered'**
  String get readerAlignCenter;

  /// No description provided for @readerAlignDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get readerAlignDefault;

  /// No description provided for @readerFontDefault.
  ///
  /// In en, this message translates to:
  /// **'Publication / system default'**
  String get readerFontDefault;

  /// No description provided for @dataManagement.
  ///
  /// In en, this message translates to:
  /// **'Data management'**
  String get dataManagement;

  /// No description provided for @remoteBackup.
  ///
  /// In en, this message translates to:
  /// **'Encrypted WebDAV backup'**
  String get remoteBackup;

  /// No description provided for @remoteBackupUpload.
  ///
  /// In en, this message translates to:
  /// **'Encrypt and upload'**
  String get remoteBackupUpload;

  /// No description provided for @remoteBackupPreview.
  ///
  /// In en, this message translates to:
  /// **'Download and preview'**
  String get remoteBackupPreview;

  /// No description provided for @remoteBackupInfo.
  ///
  /// In en, this message translates to:
  /// **'Manual uploads include notes, quotes, search history, source paths, covers and fonts. Book files are excluded. Maximum encrypted size is 32 MiB.'**
  String get remoteBackupInfo;

  /// No description provided for @remoteBackupSecret.
  ///
  /// In en, this message translates to:
  /// **'The ID is visible to the server. Keep the ID and your separate passphrase. A lost passphrase cannot be recovered.'**
  String get remoteBackupSecret;

  /// No description provided for @remoteBackupId.
  ///
  /// In en, this message translates to:
  /// **'Backup ID'**
  String get remoteBackupId;

  /// No description provided for @remoteBackupRoot.
  ///
  /// In en, this message translates to:
  /// **'Separate HTTPS backup folder'**
  String get remoteBackupRoot;

  /// No description provided for @remoteBackupPassword.
  ///
  /// In en, this message translates to:
  /// **'WebDAV password'**
  String get remoteBackupPassword;

  /// No description provided for @remoteBackupPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Backup passphrase (12+ characters)'**
  String get remoteBackupPassphrase;

  /// No description provided for @remoteBackupRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat backup passphrase'**
  String get remoteBackupRepeat;

  /// No description provided for @remoteBackupMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passphrases do not match.'**
  String get remoteBackupMismatch;

  /// No description provided for @remoteBackupInput.
  ///
  /// In en, this message translates to:
  /// **'Fill all fields. Use 1–48 letters A–Z, digits, hyphens or underscores for the ID. Choose a passphrase different from your WebDAV password.'**
  String get remoteBackupInput;

  /// No description provided for @remoteBackupDirectory.
  ///
  /// In en, this message translates to:
  /// **'Use a separate HTTPS folder that does not overlap a file source or progress folder.'**
  String get remoteBackupDirectory;

  /// No description provided for @remoteBackupExists.
  ///
  /// In en, this message translates to:
  /// **'This ID already exists. Choose another to avoid overwriting it.'**
  String get remoteBackupExists;

  /// No description provided for @remoteBackupMissing.
  ///
  /// In en, this message translates to:
  /// **'Backup not found. Check the folder and ID.'**
  String get remoteBackupMissing;

  /// No description provided for @remoteBackupLimit.
  ///
  /// In en, this message translates to:
  /// **'Backup exceeds 32 MiB or the server limit.'**
  String get remoteBackupLimit;

  /// No description provided for @remoteBackupInvalid.
  ///
  /// In en, this message translates to:
  /// **'Incorrect passphrase or damaged backup. Nothing was restored.'**
  String get remoteBackupInvalid;

  /// No description provided for @remoteBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed. Check the network, folder permissions and device storage.'**
  String get remoteBackupFailed;

  /// No description provided for @remoteBackupPending.
  ///
  /// In en, this message translates to:
  /// **'Upload unconfirmed. Download this ID to check before uploading again.'**
  String get remoteBackupPending;

  /// No description provided for @remoteBackupVerified.
  ///
  /// In en, this message translates to:
  /// **'Upload verified. Keep this backup ID'**
  String get remoteBackupVerified;

  /// No description provided for @remoteBackupSending.
  ///
  /// In en, this message translates to:
  /// **'Encrypting, uploading and verifying…'**
  String get remoteBackupSending;

  /// No description provided for @remoteBackupReceiving.
  ///
  /// In en, this message translates to:
  /// **'Downloading, decrypting and verifying…'**
  String get remoteBackupReceiving;

  /// No description provided for @backupRestore.
  ///
  /// In en, this message translates to:
  /// **'Backup and restore'**
  String get backupRestore;

  /// No description provided for @backupExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export backup'**
  String get backupExportTitle;

  /// No description provided for @backupRestoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup'**
  String get backupRestoreTitle;

  /// No description provided for @backupContents.
  ///
  /// In en, this message translates to:
  /// **'Includes library metadata, progress, collections, bookmarks, annotations, reading statistics, settings and fonts.'**
  String get backupContents;

  /// No description provided for @backupIncludeBooks.
  ///
  /// In en, this message translates to:
  /// **'Include available local book files'**
  String get backupIncludeBooks;

  /// No description provided for @backupMergePolicy.
  ///
  /// In en, this message translates to:
  /// **'Restores merge data and keep local records on conflicts. Credentials held in secure storage need to be entered again.'**
  String get backupMergePolicy;

  /// No description provided for @backupExport.
  ///
  /// In en, this message translates to:
  /// **'Export to a folder or system share sheet'**
  String get backupExport;

  /// No description provided for @backupChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose and validate a backup'**
  String get backupChoose;

  /// No description provided for @backupApply.
  ///
  /// In en, this message translates to:
  /// **'Merge and restore'**
  String get backupApply;

  /// No description provided for @backupCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating backup…'**
  String get backupCreating;

  /// No description provided for @backupChecking.
  ///
  /// In en, this message translates to:
  /// **'Validating backup…'**
  String get backupChecking;

  /// No description provided for @backupRestoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring…'**
  String get backupRestoring;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup saved to the selected folder.'**
  String get backupSaved;

  /// No description provided for @backupShared.
  ///
  /// In en, this message translates to:
  /// **'Backup handed to the system share sheet.'**
  String get backupShared;

  /// No description provided for @backupSettingsPending.
  ///
  /// In en, this message translates to:
  /// **'The library is preserved. Some settings still need recovery.'**
  String get backupSettingsPending;

  /// No description provided for @backupRecoveryDone.
  ///
  /// In en, this message translates to:
  /// **'Pending recovery completed.'**
  String get backupRecoveryDone;

  /// No description provided for @backupRelinkHint.
  ///
  /// In en, this message translates to:
  /// **'Books without packaged files retain source hints. Relink them using Repair in the library.'**
  String get backupRelinkHint;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup operation failed. {error}'**
  String backupFailed(String error);

  /// No description provided for @backupRestored.
  ///
  /// In en, this message translates to:
  /// **'Added {added} books and kept {kept} local books.'**
  String backupRestored(int added, int kept);

  /// No description provided for @backupPreview.
  ///
  /// In en, this message translates to:
  /// **'{books} books · {bookmarks} bookmarks · {notes} annotations\n{files} packaged files · {missing} unpackaged or unavailable files'**
  String backupPreview(
    int books,
    int bookmarks,
    int notes,
    int files,
    int missing,
  );

  /// No description provided for @readerAssistance.
  ///
  /// In en, this message translates to:
  /// **'Reading assistance and keys'**
  String get readerAssistance;

  /// No description provided for @readerAutoScroll.
  ///
  /// In en, this message translates to:
  /// **'Auto scroll'**
  String get readerAutoScroll;

  /// No description provided for @readerAutoScrollHint.
  ///
  /// In en, this message translates to:
  /// **'Available in continuous scroll mode. Manual input, panels and backgrounding pause scrolling. Start again to resume. Comics pause at the end of the current chapter.'**
  String get readerAutoScrollHint;

  /// No description provided for @readerRuler.
  ///
  /// In en, this message translates to:
  /// **'Reading ruler'**
  String get readerRuler;

  /// No description provided for @readerFocusBand.
  ///
  /// In en, this message translates to:
  /// **'Focus band'**
  String get readerFocusBand;

  /// No description provided for @readerStartScroll.
  ///
  /// In en, this message translates to:
  /// **'Start scrolling'**
  String get readerStartScroll;

  /// No description provided for @readerPauseScroll.
  ///
  /// In en, this message translates to:
  /// **'Pause scrolling'**
  String get readerPauseScroll;

  /// No description provided for @readerAutoScrollFailed.
  ///
  /// In en, this message translates to:
  /// **'Scrolling failed. Start again to retry.'**
  String get readerAutoScrollFailed;

  /// No description provided for @readerAssistanceSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save assistance settings. Try again.'**
  String get readerAssistanceSaveFailed;

  /// No description provided for @readerGuidePosition.
  ///
  /// In en, this message translates to:
  /// **'Guide position'**
  String get readerGuidePosition;

  /// No description provided for @readerFocusHeight.
  ///
  /// In en, this message translates to:
  /// **'Focus band height'**
  String get readerFocusHeight;

  /// No description provided for @readerInputBindings.
  ///
  /// In en, this message translates to:
  /// **'Reading keys'**
  String get readerInputBindings;

  /// No description provided for @readerVolumeKeys.
  ///
  /// In en, this message translates to:
  /// **'Volume keys to turn pages'**
  String get readerVolumeKeys;

  /// No description provided for @readerVolumeKeysHint.
  ///
  /// In en, this message translates to:
  /// **'Volume up goes back, volume down goes forward. One page per press.'**
  String get readerVolumeKeysHint;

  /// No description provided for @readerVolumeKeysFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to configure volume keys. Turn this setting off and on to retry.'**
  String get readerVolumeKeysFailed;

  /// No description provided for @readerInputHint.
  ///
  /// In en, this message translates to:
  /// **'Select an action and press a key or chord. Text fields and panels retain their own keys. Some device keys are handled by the operating system.'**
  String get readerInputHint;

  /// No description provided for @readerPressShortcut.
  ///
  /// In en, this message translates to:
  /// **'Press a key or chord. Escape cancels.'**
  String get readerPressShortcut;

  /// No description provided for @readerShortcutConflict.
  ///
  /// In en, this message translates to:
  /// **'This key is assigned to another reading action. Choose another key.'**
  String get readerShortcutConflict;

  /// No description provided for @readerShortcutDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get readerShortcutDisabled;

  /// No description provided for @readerDisableShortcut.
  ///
  /// In en, this message translates to:
  /// **'Disable this key'**
  String get readerDisableShortcut;

  /// No description provided for @readerResetShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Reset reading keys'**
  String get readerResetShortcuts;

  /// No description provided for @readingStatistics.
  ///
  /// In en, this message translates to:
  /// **'Reading statistics'**
  String get readingStatistics;

  /// No description provided for @readingTimerPreparing.
  ///
  /// In en, this message translates to:
  /// **'Waiting for content'**
  String get readingTimerPreparing;

  /// No description provided for @readingTimerCounting.
  ///
  /// In en, this message translates to:
  /// **'Timing'**
  String get readingTimerCounting;

  /// No description provided for @readingTimerIdle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get readingTimerIdle;

  /// No description provided for @readingTimerManualPause.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get readingTimerManualPause;

  /// No description provided for @readingTimerWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for activity'**
  String get readingTimerWaiting;

  /// No description provided for @readingTimerPause.
  ///
  /// In en, this message translates to:
  /// **'Pause timer'**
  String get readingTimerPause;

  /// No description provided for @readingTimerResume.
  ///
  /// In en, this message translates to:
  /// **'Resume timer'**
  String get readingTimerResume;

  /// No description provided for @readingStatsSavePending.
  ///
  /// In en, this message translates to:
  /// **'Statistics pending'**
  String get readingStatsSavePending;

  /// No description provided for @readingStatsOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Statistics operation failed. Try again.'**
  String get readingStatsOperationFailed;

  /// No description provided for @readingStatsRules.
  ///
  /// In en, this message translates to:
  /// **'How statistics work'**
  String get readingStatsRules;

  /// No description provided for @readingStatsPolicy.
  ///
  /// In en, this message translates to:
  /// **'Opening a panel or leaving the app pauses the timer. Interact with the page to resume. After a manual pause, tap Resume timer.\n\nReading a page for 3 seconds counts as one visit. Rereading counts again. Text page counts vary by layout.'**
  String get readingStatsPolicy;

  /// No description provided for @readingIdleTimeout.
  ///
  /// In en, this message translates to:
  /// **'Pause timer after inactivity'**
  String get readingIdleTimeout;

  /// No description provided for @readingIdleSummary.
  ///
  /// In en, this message translates to:
  /// **'Pause after {minutes} min'**
  String readingIdleSummary(int minutes);

  /// No description provided for @readingIdleMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String readingIdleMinutes(int minutes);

  /// No description provided for @readingCurrentSession.
  ///
  /// In en, this message translates to:
  /// **'This session'**
  String get readingCurrentSession;

  /// No description provided for @readingStatsHistory.
  ///
  /// In en, this message translates to:
  /// **'Reading history'**
  String get readingStatsHistory;

  /// No description provided for @readingTimerSettings.
  ///
  /// In en, this message translates to:
  /// **'Timer settings'**
  String get readingTimerSettings;

  /// No description provided for @readingStatsTotals.
  ///
  /// In en, this message translates to:
  /// **'Total {duration}  ·  {pages} page visits'**
  String readingStatsTotals(String duration, int pages);

  /// No description provided for @readingEstimatedRemaining.
  ///
  /// In en, this message translates to:
  /// **'About {duration} left'**
  String readingEstimatedRemaining(String duration);

  /// No description provided for @readingEstimateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Estimate available after 3 page visits'**
  String get readingEstimateUnavailable;

  /// No description provided for @readingStatsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No previous sessions'**
  String get readingStatsEmpty;

  /// No description provided for @readingStatsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear all statistics'**
  String get readingStatsClear;

  /// No description provided for @readingStatsClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear reading statistics and history for all books. Active sessions restart from zero.'**
  String get readingStatsClearConfirm;

  /// No description provided for @readingStatsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Statistics unavailable'**
  String get readingStatsUnavailable;

  /// No description provided for @parallelReading.
  ///
  /// In en, this message translates to:
  /// **'Parallel reading'**
  String get parallelReading;

  /// No description provided for @openCompanionBook.
  ///
  /// In en, this message translates to:
  /// **'Open another book alongside'**
  String get openCompanionBook;

  /// No description provided for @closeActiveBook.
  ///
  /// In en, this message translates to:
  /// **'Close active book'**
  String get closeActiveBook;

  /// No description provided for @noCompanionBooks.
  ///
  /// In en, this message translates to:
  /// **'No other readable books'**
  String get noCompanionBooks;

  /// No description provided for @sharedImportRetained.
  ///
  /// In en, this message translates to:
  /// **'Shared files remain in the import queue. Retry now or reopen the app.'**
  String get sharedImportRetained;

  /// No description provided for @urlImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import from URL'**
  String get urlImportTitle;

  /// No description provided for @urlImportAddress.
  ///
  /// In en, this message translates to:
  /// **'Book or article URL'**
  String get urlImportAddress;

  /// No description provided for @urlImportInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an HTTP or HTTPS URL.'**
  String get urlImportInvalid;

  /// No description provided for @urlImportDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get urlImportDownloading;

  /// No description provided for @urlImportWebDocument.
  ///
  /// In en, this message translates to:
  /// **'Markdown documents require their resources. Import the document folder.'**
  String get urlImportWebDocument;

  /// No description provided for @readerFormulaUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Formula unavailable'**
  String get readerFormulaUnavailable;

  /// No description provided for @readerDirection.
  ///
  /// In en, this message translates to:
  /// **'Reading direction'**
  String get readerDirection;

  /// No description provided for @readerDirectionAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Book declaration / global default'**
  String get readerDirectionAutomatic;

  /// No description provided for @readerDirectionLtr.
  ///
  /// In en, this message translates to:
  /// **'Left to right'**
  String get readerDirectionLtr;

  /// No description provided for @readerDirectionRtl.
  ///
  /// In en, this message translates to:
  /// **'Right to left'**
  String get readerDirectionRtl;

  /// No description provided for @previewVerticalLayout.
  ///
  /// In en, this message translates to:
  /// **'Preview vertical text'**
  String get previewVerticalLayout;

  /// No description provided for @verticalSelectEnd.
  ///
  /// In en, this message translates to:
  /// **'Tap the end'**
  String get verticalSelectEnd;

  /// No description provided for @verticalGoToText.
  ///
  /// In en, this message translates to:
  /// **'Go to text'**
  String get verticalGoToText;

  /// No description provided for @previewFixedLayout.
  ///
  /// In en, this message translates to:
  /// **'Preview layout'**
  String get previewFixedLayout;

  /// No description provided for @readerFixedLayoutNotice.
  ///
  /// In en, this message translates to:
  /// **'This chapter declares a fixed layout. It is displayed as reflowable content, so text and image positions may change.'**
  String get readerFixedLayoutNotice;

  /// No description provided for @epubZoomToSelect.
  ///
  /// In en, this message translates to:
  /// **'Zoom in to select between nearby passages.'**
  String get epubZoomToSelect;

  /// No description provided for @epubPageLayout.
  ///
  /// In en, this message translates to:
  /// **'EPUB page layout'**
  String get epubPageLayout;

  /// No description provided for @epubReflow.
  ///
  /// In en, this message translates to:
  /// **'Reflowable'**
  String get epubReflow;

  /// No description provided for @epubAutoLayout.
  ///
  /// In en, this message translates to:
  /// **'Automatic (verified pages)'**
  String get epubAutoLayout;

  /// No description provided for @epubPreferFixed.
  ///
  /// In en, this message translates to:
  /// **'Prefer fixed layout'**
  String get epubPreferFixed;

  /// No description provided for @plainTextVertical.
  ///
  /// In en, this message translates to:
  /// **'Vertical text for plain chapters in TXT, MOBI and FB2'**
  String get plainTextVertical;

  /// No description provided for @epubEngine.
  ///
  /// In en, this message translates to:
  /// **'Open EPUB / KF8 with'**
  String get epubEngine;

  /// No description provided for @epubFlutter.
  ///
  /// In en, this message translates to:
  /// **'Standard reader'**
  String get epubFlutter;

  /// No description provided for @epubAutoEngine.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get epubAutoEngine;

  /// No description provided for @epubOriginalResume.
  ///
  /// In en, this message translates to:
  /// **'Closing resumes at the verified text position.'**
  String get epubOriginalResume;

  /// No description provided for @epubOriginalPosition.
  ///
  /// In en, this message translates to:
  /// **'Original layout opens by chapter. Closing restores your previous position.'**
  String get epubOriginalPosition;

  /// No description provided for @epubOpenChapter.
  ///
  /// In en, this message translates to:
  /// **'Open this chapter in the standard reader'**
  String get epubOpenChapter;

  /// No description provided for @epubOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original layout'**
  String get epubOriginal;

  /// No description provided for @epubStandard.
  ///
  /// In en, this message translates to:
  /// **'Return to standard reading'**
  String get epubStandard;

  /// No description provided for @epubOriginalFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load this chapter in its original layout. Your reading position is unchanged.'**
  String get epubOriginalFailed;

  /// No description provided for @epubWritingMode.
  ///
  /// In en, this message translates to:
  /// **'EPUB writing mode'**
  String get epubWritingMode;

  /// No description provided for @epubFollowAuthor.
  ///
  /// In en, this message translates to:
  /// **'Follow author'**
  String get epubFollowAuthor;

  /// No description provided for @epubHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Force horizontal'**
  String get epubHorizontal;

  /// No description provided for @epubVertical.
  ///
  /// In en, this message translates to:
  /// **'Force vertical'**
  String get epubVertical;

  /// No description provided for @epubVerticalUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This chapter cannot be displayed vertically. Showing horizontal text.'**
  String get epubVerticalUnavailable;

  /// No description provided for @readerVerticalLayoutNotice.
  ///
  /// In en, this message translates to:
  /// **'This chapter declares vertical writing and is displayed horizontally.'**
  String get readerVerticalLayoutNotice;

  /// No description provided for @readerFixedAndVerticalLayoutNotice.
  ///
  /// In en, this message translates to:
  /// **'This chapter declares fixed layout and vertical writing. It is displayed as horizontal reflowable content, so text, image positions, and column order may change.'**
  String get readerFixedAndVerticalLayoutNotice;

  /// No description provided for @audioPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get audioPlaying;

  /// No description provided for @audioPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get audioPaused;

  /// No description provided for @audioCompleted.
  ///
  /// In en, this message translates to:
  /// **'Playback finished'**
  String get audioCompleted;

  /// No description provided for @audioFailedStatus.
  ///
  /// In en, this message translates to:
  /// **'Playback failed'**
  String get audioFailedStatus;

  /// No description provided for @epubImages.
  ///
  /// In en, this message translates to:
  /// **'Chapter images'**
  String get epubImages;

  /// No description provided for @epubBookColors.
  ///
  /// In en, this message translates to:
  /// **'Book colors'**
  String get epubBookColors;

  /// No description provided for @epubMedia.
  ///
  /// In en, this message translates to:
  /// **'Chapter media'**
  String get epubMedia;

  /// No description provided for @epubMediaEmpty.
  ///
  /// In en, this message translates to:
  /// **'This chapter contains no audio or video.'**
  String get epubMediaEmpty;

  /// No description provided for @epubMediaUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This media is missing or cannot be played on this device.'**
  String get epubMediaUnavailable;

  /// No description provided for @epubAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get epubAudio;

  /// No description provided for @epubVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get epubVideo;

  /// No description provided for @audioPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get audioPlay;

  /// No description provided for @audioPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get audioPause;

  /// No description provided for @mediaMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get mediaMute;

  /// No description provided for @mediaUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get mediaUnmute;

  /// No description provided for @audioStop.
  ///
  /// In en, this message translates to:
  /// **'End playback'**
  String get audioStop;

  /// No description provided for @audioPreviousTrack.
  ///
  /// In en, this message translates to:
  /// **'Previous track'**
  String get audioPreviousTrack;

  /// No description provided for @audioNextTrack.
  ///
  /// In en, this message translates to:
  /// **'Next track'**
  String get audioNextTrack;

  /// No description provided for @audioTitle.
  ///
  /// In en, this message translates to:
  /// **'Audiobook'**
  String get audioTitle;

  /// No description provided for @audioImport.
  ///
  /// In en, this message translates to:
  /// **'Import audio files'**
  String get audioImport;

  /// No description provided for @audioPairingHint.
  ///
  /// In en, this message translates to:
  /// **'Import MP3, M4A or M4B tracks for this book. Audio and text resume independently. Import the original file again to repair a missing track.'**
  String get audioPairingHint;

  /// No description provided for @audioEmpty.
  ///
  /// In en, this message translates to:
  /// **'No audio tracks paired with this book.'**
  String get audioEmpty;

  /// No description provided for @audioFailed.
  ///
  /// In en, this message translates to:
  /// **'Audio unavailable. Retry playback or import the original file again.'**
  String get audioFailed;

  /// No description provided for @audioRestart.
  ///
  /// In en, this message translates to:
  /// **'Play from the beginning'**
  String get audioRestart;

  /// No description provided for @audioStartOnly.
  ///
  /// In en, this message translates to:
  /// **'Play from beginning only'**
  String get audioStartOnly;

  /// No description provided for @audioStartOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'This file cannot seek or resume after reopening. Playback starts from the beginning; your saved progress will not move backwards.'**
  String get audioStartOnlyHint;

  /// No description provided for @speechSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get speechSystem;

  /// No description provided for @speechEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable for this session'**
  String get speechEnable;

  /// No description provided for @speechOffline.
  ///
  /// In en, this message translates to:
  /// **'Switch to offline speech'**
  String get speechOffline;

  /// No description provided for @speechEdgeName.
  ///
  /// In en, this message translates to:
  /// **'Edge'**
  String get speechEdgeName;

  /// No description provided for @speechEdge.
  ///
  /// In en, this message translates to:
  /// **'Edge online speech (experimental)'**
  String get speechEdge;

  /// No description provided for @speechEdgeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Enable experimental Edge speech?'**
  String get speechEdgeConfirm;

  /// No description provided for @speechEdgePrivacy.
  ///
  /// In en, this message translates to:
  /// **'For non-commercial use only. This fetches voices online. During playback, the app sends each current passage to Microsoft. Previews send only a fixed sample. Select System or restart the app to return to offline speech.'**
  String get speechEdgePrivacy;

  /// No description provided for @speechEdgeError.
  ///
  /// In en, this message translates to:
  /// **'Online speech failed. Check the network and book files, or switch to offline speech and resume.'**
  String get speechEdgeError;

  /// No description provided for @speechMimo.
  ///
  /// In en, this message translates to:
  /// **'MiMo'**
  String get speechMimo;

  /// No description provided for @speechMimoConfirm.
  ///
  /// In en, this message translates to:
  /// **'Enable Xiaomi MiMo speech?'**
  String get speechMimoConfirm;

  /// No description provided for @speechMimoPrivacy.
  ///
  /// In en, this message translates to:
  /// **'During playback, the app sends each current passage to Xiaomi MiMo. Previews send only a fixed sample. Both may incur charges. Your key is stored securely on this device. Restarting the app restores offline speech.'**
  String get speechMimoPrivacy;

  /// No description provided for @speechMimoKey.
  ///
  /// In en, this message translates to:
  /// **'MiMo API key'**
  String get speechMimoKey;

  /// No description provided for @speechMimoKeyInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check the MiMo API key for spaces or invalid characters.'**
  String get speechMimoKeyInvalid;

  /// No description provided for @speechMimoKeySaved.
  ///
  /// In en, this message translates to:
  /// **'MiMo API key saved'**
  String get speechMimoKeySaved;

  /// No description provided for @speechMimoKeyDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete the MiMo API key saved on this device?'**
  String get speechMimoKeyDelete;

  /// No description provided for @speechMimoKeyChange.
  ///
  /// In en, this message translates to:
  /// **'Changing or deleting your key pauses MiMo playback and switches to system speech.'**
  String get speechMimoKeyChange;

  /// No description provided for @speechMimoError.
  ///
  /// In en, this message translates to:
  /// **'MiMo speech failed. Check your API key, balance, and network, then retry or switch to offline speech.'**
  String get speechMimoError;

  /// No description provided for @speechTitle.
  ///
  /// In en, this message translates to:
  /// **'Read aloud'**
  String get speechTitle;

  /// No description provided for @speechPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get speechPause;

  /// No description provided for @speechPlay.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get speechPlay;

  /// No description provided for @speechStop.
  ///
  /// In en, this message translates to:
  /// **'End playback and clear queue'**
  String get speechStop;

  /// No description provided for @speechPlaying.
  ///
  /// In en, this message translates to:
  /// **'Reading aloud'**
  String get speechPlaying;

  /// No description provided for @speechPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get speechPaused;

  /// No description provided for @speechCompleted.
  ///
  /// In en, this message translates to:
  /// **'Playback finished'**
  String get speechCompleted;

  /// No description provided for @speechFailed.
  ///
  /// In en, this message translates to:
  /// **'Playback failed'**
  String get speechFailed;

  /// No description provided for @speechFromHere.
  ///
  /// In en, this message translates to:
  /// **'Read from current position'**
  String get speechFromHere;

  /// No description provided for @speechAddQueue.
  ///
  /// In en, this message translates to:
  /// **'Add book to queue'**
  String get speechAddQueue;

  /// No description provided for @speechErrorHint.
  ///
  /// In en, this message translates to:
  /// **'Check installed offline voices and book files, then retry.'**
  String get speechErrorHint;

  /// No description provided for @speechPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous passage'**
  String get speechPrevious;

  /// No description provided for @speechNext.
  ///
  /// In en, this message translates to:
  /// **'Next passage'**
  String get speechNext;

  /// No description provided for @speechFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow the spoken passage'**
  String get speechFollow;

  /// No description provided for @speechRate.
  ///
  /// In en, this message translates to:
  /// **'Speech rate'**
  String get speechRate;

  /// No description provided for @voicePicker.
  ///
  /// In en, this message translates to:
  /// **'Choose voice'**
  String get voicePicker;

  /// No description provided for @voiceLanguages.
  ///
  /// In en, this message translates to:
  /// **'Language and region'**
  String get voiceLanguages;

  /// No description provided for @voiceAllLanguages.
  ///
  /// In en, this message translates to:
  /// **'All languages'**
  String get voiceAllLanguages;

  /// No description provided for @voiceAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get voiceAll;

  /// No description provided for @voiceFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get voiceFemale;

  /// No description provided for @voiceMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get voiceMale;

  /// No description provided for @voiceSearch.
  ///
  /// In en, this message translates to:
  /// **'Search voices, languages or codes'**
  String get voiceSearch;

  /// No description provided for @voiceRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently used'**
  String get voiceRecent;

  /// No description provided for @voicePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get voicePreview;

  /// No description provided for @voiceStop.
  ///
  /// In en, this message translates to:
  /// **'Stop preview'**
  String get voiceStop;

  /// No description provided for @voiceEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching voices'**
  String get voiceEmpty;

  /// No description provided for @voiceReset.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get voiceReset;

  /// No description provided for @voicePreviewFailed.
  ///
  /// In en, this message translates to:
  /// **'Preview failed. Try again.'**
  String get voicePreviewFailed;

  /// No description provided for @voiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not load voices. Try again.'**
  String get voiceUnavailable;

  /// No description provided for @speechVoice.
  ///
  /// In en, this message translates to:
  /// **'Offline voice'**
  String get speechVoice;

  /// No description provided for @speechSystemVoice.
  ///
  /// In en, this message translates to:
  /// **'System language voice'**
  String get speechSystemVoice;

  /// No description provided for @speechQueue.
  ///
  /// In en, this message translates to:
  /// **'Playback queue'**
  String get speechQueue;

  /// No description provided for @wifiTransferTitle.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi transfer'**
  String get wifiTransferTitle;

  /// No description provided for @wifiTransferHelp.
  ///
  /// In en, this message translates to:
  /// **'Connect your computer to the same local network. Open the address in a browser and enter the connection code. Supports CBZ, EPUB, PDF, TXT, MOBI, FB2, MP3, M4A and M4B files, up to 2 GiB each. Transfers are unencrypted; use a trusted local network. Reception stops after 10 idle minutes. Uploading and importing pause the idle timer.'**
  String get wifiTransferHelp;

  /// No description provided for @wifiCopyAddress.
  ///
  /// In en, this message translates to:
  /// **'Copy address'**
  String get wifiCopyAddress;

  /// No description provided for @wifiConnectionCode.
  ///
  /// In en, this message translates to:
  /// **'Connection code'**
  String get wifiConnectionCode;

  /// No description provided for @wifiTransferRunning.
  ///
  /// In en, this message translates to:
  /// **'Receiving is enabled. Keep Fbooks in the foreground on mobile. Received books are imported automatically.'**
  String get wifiTransferRunning;

  /// No description provided for @wifiNoAddress.
  ///
  /// In en, this message translates to:
  /// **'No local IPv4 address found. Connect to Wi-Fi and retry.'**
  String get wifiNoAddress;

  /// No description provided for @wifiNetworkAddress.
  ///
  /// In en, this message translates to:
  /// **'Network address'**
  String get wifiNetworkAddress;

  /// No description provided for @wifiQueueHelp.
  ///
  /// In en, this message translates to:
  /// **'Received files are imported automatically. Failed files are kept for retry in Transfers.'**
  String get wifiQueueHelp;

  /// No description provided for @wifiTransferError.
  ///
  /// In en, this message translates to:
  /// **'Transfer failed. Check the local network and available storage, then retry.'**
  String get wifiTransferError;

  /// No description provided for @wifiStopTransfer.
  ///
  /// In en, this message translates to:
  /// **'Stop receiving'**
  String get wifiStopTransfer;

  /// No description provided for @wifiStartTransfer.
  ///
  /// In en, this message translates to:
  /// **'Start receiving'**
  String get wifiStartTransfer;

  /// No description provided for @wifiPendingFiles.
  ///
  /// In en, this message translates to:
  /// **'{count} files pending import'**
  String wifiPendingFiles(int count);

  /// No description provided for @mediaOverlayTitle.
  ///
  /// In en, this message translates to:
  /// **'EPUB narration'**
  String get mediaOverlayTitle;

  /// No description provided for @mediaOverlayStart.
  ///
  /// In en, this message translates to:
  /// **'Play EPUB narration'**
  String get mediaOverlayStart;

  /// No description provided for @mediaOverlayRestart.
  ///
  /// In en, this message translates to:
  /// **'Restart EPUB narration'**
  String get mediaOverlayRestart;

  /// No description provided for @mediaOverlayFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow narrated passages'**
  String get mediaOverlayFollow;

  /// No description provided for @mediaOverlayCue.
  ///
  /// In en, this message translates to:
  /// **'Narration cue'**
  String get mediaOverlayCue;

  /// No description provided for @audioOpenPlayer.
  ///
  /// In en, this message translates to:
  /// **'Open player'**
  String get audioOpenPlayer;

  /// No description provided for @audiobookshelfAddServer.
  ///
  /// In en, this message translates to:
  /// **'Add Audiobookshelf server'**
  String get audiobookshelfAddServer;

  /// No description provided for @audiobookshelfApiToken.
  ///
  /// In en, this message translates to:
  /// **'API Token'**
  String get audiobookshelfApiToken;

  /// No description provided for @audiobookshelfReportListening.
  ///
  /// In en, this message translates to:
  /// **'Report listening history'**
  String get audiobookshelfReportListening;

  /// No description provided for @audiobookshelfReportListeningHelp.
  ///
  /// In en, this message translates to:
  /// **'Send listening times and positions when playback pauses or ends. Offline sessions retry later and may update server progress. Turning this off discards unsent sessions.'**
  String get audiobookshelfReportListeningHelp;

  /// No description provided for @audiobookshelfTokenHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter an Audiobookshelf API token. Download permission follows the server account.'**
  String get audiobookshelfTokenHelp;

  /// No description provided for @audiobookshelfLibraries.
  ///
  /// In en, this message translates to:
  /// **'Audiobook libraries'**
  String get audiobookshelfLibraries;

  /// No description provided for @audiobookshelfSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the Audiobookshelf server. Retry to continue.'**
  String get audiobookshelfSaveFailed;

  /// No description provided for @audiobookshelfTokenRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter an API token.'**
  String get audiobookshelfTokenRequired;

  /// No description provided for @audiobookshelfDuplicateServer.
  ///
  /// In en, this message translates to:
  /// **'This Audiobookshelf server is already configured.'**
  String get audiobookshelfDuplicateServer;

  /// No description provided for @metadataEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit book metadata'**
  String get metadataEdit;

  /// No description provided for @metadataTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get metadataTitle;

  /// No description provided for @metadataAuthors.
  ///
  /// In en, this message translates to:
  /// **'Authors'**
  String get metadataAuthors;

  /// No description provided for @metadataDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get metadataDescription;

  /// No description provided for @metadataPublisher.
  ///
  /// In en, this message translates to:
  /// **'Publisher'**
  String get metadataPublisher;

  /// No description provided for @metadataLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get metadataLanguage;

  /// No description provided for @metadataIdentifier.
  ///
  /// In en, this message translates to:
  /// **'ISBN / GTIN'**
  String get metadataIdentifier;

  /// No description provided for @metadataSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get metadataSeries;

  /// No description provided for @metadataSeriesNumber.
  ///
  /// In en, this message translates to:
  /// **'Series number'**
  String get metadataSeriesNumber;

  /// No description provided for @metadataRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get metadataRating;

  /// No description provided for @metadataUnrated.
  ///
  /// In en, this message translates to:
  /// **'Not rated'**
  String get metadataUnrated;

  /// No description provided for @metadataClearRating.
  ///
  /// In en, this message translates to:
  /// **'Clear rating'**
  String get metadataClearRating;

  /// No description provided for @metadataFollowSource.
  ///
  /// In en, this message translates to:
  /// **'Restore source value'**
  String get metadataFollowSource;

  /// No description provided for @metadataOnePerLine.
  ///
  /// In en, this message translates to:
  /// **'One item per line'**
  String get metadataOnePerLine;

  /// No description provided for @metadataDateHint.
  ///
  /// In en, this message translates to:
  /// **'YYYY-MM-DD'**
  String get metadataDateHint;

  /// No description provided for @metadataInvalidTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter a title.'**
  String get metadataInvalidTitle;

  /// No description provided for @metadataInvalidDate.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid date as YYYY-MM-DD.'**
  String get metadataInvalidDate;

  /// No description provided for @metadataSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to save. Your edits are retained; please retry.'**
  String get metadataSaveFailed;

  /// No description provided for @metadataConflict.
  ///
  /// In en, this message translates to:
  /// **'This book was edited elsewhere. Reopen the editor to load the latest changes.'**
  String get metadataConflict;

  /// No description provided for @metadataMissing.
  ///
  /// In en, this message translates to:
  /// **'This book is no longer in the library.'**
  String get metadataMissing;

  /// No description provided for @sortRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get sortRating;

  /// No description provided for @metadataOverrideHint.
  ///
  /// In en, this message translates to:
  /// **'Your edits are kept when source metadata is refreshed. Use the reset icon to follow the source again.'**
  String get metadataOverrideHint;

  /// No description provided for @publicationShareFile.
  ///
  /// In en, this message translates to:
  /// **'Share book file'**
  String get publicationShareFile;

  /// No description provided for @publicationShareMetadata.
  ///
  /// In en, this message translates to:
  /// **'Share book information'**
  String get publicationShareMetadata;

  /// No description provided for @publicationSaveFile.
  ///
  /// In en, this message translates to:
  /// **'Export book copy'**
  String get publicationSaveFile;

  /// No description provided for @publicationSaveMetadata.
  ///
  /// In en, this message translates to:
  /// **'Export book information'**
  String get publicationSaveMetadata;

  /// No description provided for @publicationReveal.
  ///
  /// In en, this message translates to:
  /// **'Show in file manager'**
  String get publicationReveal;

  /// No description provided for @publicationFileMenu.
  ///
  /// In en, this message translates to:
  /// **'Book file actions'**
  String get publicationFileMenu;

  /// No description provided for @publicationFileBusy.
  ///
  /// In en, this message translates to:
  /// **'Preparing file…'**
  String get publicationFileBusy;

  /// No description provided for @publicationFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to complete the file action. Check that the local file is available, then retry.'**
  String get publicationFileFailed;

  /// No description provided for @publicationCopySaved.
  ///
  /// In en, this message translates to:
  /// **'Copy exported.'**
  String get publicationCopySaved;

  /// No description provided for @publicationFileLocation.
  ///
  /// In en, this message translates to:
  /// **'Local file'**
  String get publicationFileLocation;

  /// No description provided for @publicationManagedFile.
  ///
  /// In en, this message translates to:
  /// **'Managed by Fbooks'**
  String get publicationManagedFile;

  /// No description provided for @publicationOriginalFile.
  ///
  /// In en, this message translates to:
  /// **'Original local file'**
  String get publicationOriginalFile;

  /// No description provided for @publicationNoLocalFile.
  ///
  /// In en, this message translates to:
  /// **'Not available locally'**
  String get publicationNoLocalFile;

  /// No description provided for @importFolder.
  ///
  /// In en, this message translates to:
  /// **'Import folder'**
  String get importFolder;

  /// No description provided for @importImageFolder.
  ///
  /// In en, this message translates to:
  /// **'Import image folder'**
  String get importImageFolder;

  /// No description provided for @imageFolderDescription.
  ///
  /// In en, this message translates to:
  /// **'Copy supported images into a comic book. The source folder is kept unchanged.'**
  String get imageFolderDescription;

  /// No description provided for @collectionMembershipLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Collection membership could not be loaded. Retry before changing it.'**
  String get collectionMembershipLoadFailed;

  /// No description provided for @collectionMembershipSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to update this collection. No changes were saved. Retry.'**
  String get collectionMembershipSaveFailed;

  /// No description provided for @browseSourceChanged.
  ///
  /// In en, this message translates to:
  /// **'The source configuration changed. Open the source again to continue.'**
  String get browseSourceChanged;

  /// No description provided for @browseNoSources.
  ///
  /// In en, this message translates to:
  /// **'Add a catalog, book server or network folder in Sources to start browsing.'**
  String get browseNoSources;

  /// No description provided for @importLocalFiles.
  ///
  /// In en, this message translates to:
  /// **'Local files'**
  String get importLocalFiles;

  /// No description provided for @mansouManageSources.
  ///
  /// In en, this message translates to:
  /// **'Manage server sources'**
  String get mansouManageSources;

  /// No description provided for @mansouAdministrationScope.
  ///
  /// In en, this message translates to:
  /// **'Server: {server}. Changes apply to everyone using this server; search scope is a local preference.'**
  String mansouAdministrationScope(String server);

  /// No description provided for @mansouAllEnabledStates.
  ///
  /// In en, this message translates to:
  /// **'All states'**
  String get mansouAllEnabledStates;

  /// No description provided for @mansouSourceEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get mansouSourceEnabled;

  /// No description provided for @mansouSourceDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get mansouSourceDisabled;

  /// No description provided for @mansouFavoriteSources.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get mansouFavoriteSources;

  /// No description provided for @mansouSourcesSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String mansouSourcesSelected(int count);

  /// No description provided for @mansouEnableSources.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get mansouEnableSources;

  /// No description provided for @mansouDisableSources.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get mansouDisableSources;

  /// No description provided for @mansouSourceChangesFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} source changes failed. Retry keeps the original target.'**
  String mansouSourceChangesFailed(int count);

  /// No description provided for @mansouHealthUnknown.
  ///
  /// In en, this message translates to:
  /// **'Health unknown'**
  String get mansouHealthUnknown;

  /// No description provided for @mansouHealthAvailable.
  ///
  /// In en, this message translates to:
  /// **'Recently available'**
  String get mansouHealthAvailable;

  /// No description provided for @mansouHealthUnstable.
  ///
  /// In en, this message translates to:
  /// **'Intermittent errors'**
  String get mansouHealthUnstable;

  /// No description provided for @mansouHealthSuspectedBroken.
  ///
  /// In en, this message translates to:
  /// **'Suspected failure'**
  String get mansouHealthSuspectedBroken;

  /// No description provided for @mansouHealthRestricted.
  ///
  /// In en, this message translates to:
  /// **'Access restricted'**
  String get mansouHealthRestricted;

  /// No description provided for @mansouSourceLimited.
  ///
  /// In en, this message translates to:
  /// **'Limited capabilities'**
  String get mansouSourceLimited;

  /// No description provided for @mansouQualityObserving.
  ///
  /// In en, this message translates to:
  /// **'Observing'**
  String get mansouQualityObserving;

  /// No description provided for @mansouQualityNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal quality'**
  String get mansouQualityNormal;

  /// No description provided for @mansouQualityPreferred.
  ///
  /// In en, this message translates to:
  /// **'Preferred quality'**
  String get mansouQualityPreferred;

  /// No description provided for @mansouQualityDegraded.
  ///
  /// In en, this message translates to:
  /// **'Degraded quality'**
  String get mansouQualityDegraded;

  /// No description provided for @mansouQualityIsolated.
  ///
  /// In en, this message translates to:
  /// **'Quality cooldown'**
  String get mansouQualityIsolated;

  /// No description provided for @mansouSearchSelectionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Some selected server sources are no longer available. Review your search scope.'**
  String get mansouSearchSelectionUnavailable;

  /// No description provided for @mansouNoSources.
  ///
  /// In en, this message translates to:
  /// **'No matching sources'**
  String get mansouNoSources;

  /// No description provided for @collapsePlayback.
  ///
  /// In en, this message translates to:
  /// **'Collapse player'**
  String get collapsePlayback;

  /// No description provided for @expandPlayback.
  ///
  /// In en, this message translates to:
  /// **'Expand player'**
  String get expandPlayback;

  /// No description provided for @transferTasks.
  ///
  /// In en, this message translates to:
  /// **'Transfers'**
  String get transferTasks;

  /// No description provided for @transferAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get transferAll;

  /// No description provided for @transferDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get transferDownloads;

  /// No description provided for @transferClearFinished.
  ///
  /// In en, this message translates to:
  /// **'Clear finished tasks'**
  String get transferClearFinished;

  /// No description provided for @transferEmpty.
  ///
  /// In en, this message translates to:
  /// **'No transfer tasks'**
  String get transferEmpty;

  /// No description provided for @transferWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to transfer'**
  String get transferWaiting;

  /// No description provided for @transferReceiving.
  ///
  /// In en, this message translates to:
  /// **'Receiving'**
  String get transferReceiving;

  /// No description provided for @transferWaitingImport.
  ///
  /// In en, this message translates to:
  /// **'Waiting to import'**
  String get transferWaitingImport;

  /// No description provided for @transferCompleted.
  ///
  /// In en, this message translates to:
  /// **'Added to library'**
  String get transferCompleted;

  /// No description provided for @transferDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Already in library'**
  String get transferDuplicate;

  /// No description provided for @transferFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get transferFailed;

  /// No description provided for @transferCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get transferCancelled;

  /// No description provided for @transferSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get transferSkipped;

  /// No description provided for @transferSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get transferSkip;

  /// No description provided for @transferFailureHelp.
  ///
  /// In en, this message translates to:
  /// **'Processing failed. Retry to continue.'**
  String get transferFailureHelp;

  /// No description provided for @transferStorageLow.
  ///
  /// In en, this message translates to:
  /// **'Not enough device storage. Free space and retry.'**
  String get transferStorageLow;

  /// No description provided for @transferStorageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Device storage could not be checked. Reception is paused; retry later.'**
  String get transferStorageUnavailable;

  /// No description provided for @wifiTransferSecurity.
  ///
  /// In en, this message translates to:
  /// **'Transfers are unencrypted. Use a trusted local network.'**
  String get wifiTransferSecurity;

  /// No description provided for @transferWaitingUpload.
  ///
  /// In en, this message translates to:
  /// **'Waiting for browser upload'**
  String get transferWaitingUpload;

  /// No description provided for @transferImportFailureHelp.
  ///
  /// In en, this message translates to:
  /// **'The received file is kept. Retry import, or skip to remove this pending file.'**
  String get transferImportFailureHelp;

  /// No description provided for @transferUploadFailureHelp.
  ///
  /// In en, this message translates to:
  /// **'Upload did not finish. Continue in the original browser, or skip this book.'**
  String get transferUploadFailureHelp;

  /// No description provided for @audioSeries.
  ///
  /// In en, this message translates to:
  /// **'Audiobook series'**
  String get audioSeries;

  /// No description provided for @audioStandalone.
  ///
  /// In en, this message translates to:
  /// **'Standalone audiobooks'**
  String get audioStandalone;

  /// No description provided for @audioBooksCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String audioBooksCount(int count);

  /// No description provided for @audioTracksCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track} other{{count} tracks}}'**
  String audioTracksCount(int count);

  /// No description provided for @defaultCovers.
  ///
  /// In en, this message translates to:
  /// **'Default covers'**
  String get defaultCovers;

  /// No description provided for @defaultCoversDescription.
  ///
  /// In en, this message translates to:
  /// **'Used only when a book has no usable cover.'**
  String get defaultCoversDescription;

  /// No description provided for @bookDefaultCover.
  ///
  /// In en, this message translates to:
  /// **'Book default cover'**
  String get bookDefaultCover;

  /// No description provided for @audiobookDefaultCover.
  ///
  /// In en, this message translates to:
  /// **'Audiobook default cover'**
  String get audiobookDefaultCover;

  /// No description provided for @coverStyleInk.
  ///
  /// In en, this message translates to:
  /// **'Ink wash'**
  String get coverStyleInk;

  /// No description provided for @coverStyleColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get coverStyleColor;

  /// No description provided for @coverStyleSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save cover selection. Please try again.'**
  String get coverStyleSaveFailed;

  /// No description provided for @bookSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get bookSeries;

  /// No description provided for @booksWithoutSeries.
  ///
  /// In en, this message translates to:
  /// **'Without a series'**
  String get booksWithoutSeries;

  /// No description provided for @seriesBooksCount.
  ///
  /// In en, this message translates to:
  /// **'{count} books'**
  String seriesBooksCount(int count);

  /// No description provided for @audioImportOrganization.
  ///
  /// In en, this message translates to:
  /// **'Organize audio import'**
  String get audioImportOrganization;

  /// No description provided for @audioImportOrganizationHint.
  ///
  /// In en, this message translates to:
  /// **'Audio files may be tracks of one book. Choose how to organize them.'**
  String get audioImportOrganizationHint;

  /// No description provided for @audioImportAsBook.
  ///
  /// In en, this message translates to:
  /// **'Import as one audiobook'**
  String get audioImportAsBook;

  /// No description provided for @audioImportToBook.
  ///
  /// In en, this message translates to:
  /// **'Add to an existing audiobook'**
  String get audioImportToBook;

  /// No description provided for @audioImportSeparately.
  ///
  /// In en, this message translates to:
  /// **'Import each file separately'**
  String get audioImportSeparately;

  /// No description provided for @audioChooseTargetBook.
  ///
  /// In en, this message translates to:
  /// **'Choose an audiobook'**
  String get audioChooseTargetBook;

  /// No description provided for @audioImportOrderHint.
  ///
  /// In en, this message translates to:
  /// **'Files are sorted by number in their names. Adjust the playback order if needed.'**
  String get audioImportOrderHint;

  /// No description provided for @audioMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get audioMoveUp;

  /// No description provided for @audioMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get audioMoveDown;

  /// No description provided for @audioConfirmImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get audioConfirmImport;

  /// No description provided for @audioOrganizeTracks.
  ///
  /// In en, this message translates to:
  /// **'Organize tracks'**
  String get audioOrganizeTracks;

  /// No description provided for @audioOrganizationHint.
  ///
  /// In en, this message translates to:
  /// **'Change playback order or select tracks to move to another audiobook. Related playback stops and keeps its position.'**
  String get audioOrganizationHint;

  /// No description provided for @audioOrganizationConflict.
  ///
  /// In en, this message translates to:
  /// **'The books or tracks changed, or the destination contains the same audio. Review the tracks before trying again.'**
  String get audioOrganizationConflict;

  /// No description provided for @audioOrganizationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not finish organizing. Check the books and files before trying again.'**
  String get audioOrganizationFailed;

  /// No description provided for @audioMoveTracks.
  ///
  /// In en, this message translates to:
  /// **'Move to another audiobook'**
  String get audioMoveTracks;

  /// No description provided for @audioNoTargetBook.
  ///
  /// In en, this message translates to:
  /// **'There are no other downloaded audiobooks. Import the destination book first.'**
  String get audioNoTargetBook;

  /// No description provided for @audioMoveTracksConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Move {count} tracks to “{title}”? Files and playback positions are retained. If the original book becomes empty, its reading history and collection memberships are merged and the empty entry is removed. Destination book metadata is retained.'**
  String audioMoveTracksConfirmation(int count, String title);

  /// No description provided for @openSeries.
  ///
  /// In en, this message translates to:
  /// **'Open series'**
  String get openSeries;

  /// No description provided for @selectSeriesBooks.
  ///
  /// In en, this message translates to:
  /// **'Select books in series'**
  String get selectSeriesBooks;

  /// No description provided for @seriesActions.
  ///
  /// In en, this message translates to:
  /// **'Series actions'**
  String get seriesActions;

  /// No description provided for @groupBooksBySeries.
  ///
  /// In en, this message translates to:
  /// **'Books: group by series'**
  String get groupBooksBySeries;

  /// No description provided for @showIndividualBooks.
  ///
  /// In en, this message translates to:
  /// **'Books: show individually'**
  String get showIndividualBooks;

  /// No description provided for @bookGroupingSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the library view. Please try again.'**
  String get bookGroupingSaveFailed;

  /// No description provided for @ordinaryBooksLabel.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get ordinaryBooksLabel;

  /// No description provided for @annotationValid.
  ///
  /// In en, this message translates to:
  /// **'Valid'**
  String get annotationValid;

  /// No description provided for @annotationPending.
  ///
  /// In en, this message translates to:
  /// **'Pending confirmation'**
  String get annotationPending;

  /// No description provided for @annotationUnlocatable.
  ///
  /// In en, this message translates to:
  /// **'Unable to locate'**
  String get annotationUnlocatable;

  /// No description provided for @annotationPendingDescription.
  ///
  /// In en, this message translates to:
  /// **'The original annotation is retained. Its position in this content has not been confirmed.'**
  String get annotationPendingDescription;

  /// No description provided for @annotationUnlocatableDescription.
  ///
  /// In en, this message translates to:
  /// **'The content or position has changed. The original annotation is retained.'**
  String get annotationUnlocatableDescription;

  /// No description provided for @versionReaderSuspended.
  ///
  /// In en, this message translates to:
  /// **'This book version has changed. Close and reopen the reader.'**
  String get versionReaderSuspended;

  /// No description provided for @publicationVersions.
  ///
  /// In en, this message translates to:
  /// **'Versions and updates'**
  String get publicationVersions;

  /// No description provided for @versionAdd.
  ///
  /// In en, this message translates to:
  /// **'Add new version'**
  String get versionAdd;

  /// No description provided for @versionStoragePolicy.
  ///
  /// In en, this message translates to:
  /// **'Old originals are kept during an update for annotation migration and recovery. After reviewing annotations, finish the update to clear them. Keeping old originals long term is optional. Original quotes and migration history are retained.'**
  String get versionStoragePolicy;

  /// No description provided for @versionFinishUpdate.
  ///
  /// In en, this message translates to:
  /// **'Finish update and clear old originals'**
  String get versionFinishUpdate;

  /// No description provided for @versionHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No version history yet. Adding a version first saves the current available original.'**
  String get versionHistoryEmpty;

  /// No description provided for @versionNumber.
  ///
  /// In en, this message translates to:
  /// **'Version {number}'**
  String versionNumber(int number);

  /// No description provided for @versionCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current reading version'**
  String get versionCurrent;

  /// No description provided for @versionOriginalMissing.
  ///
  /// In en, this message translates to:
  /// **'Original not retained'**
  String get versionOriginalMissing;

  /// No description provided for @versionKeepOriginal.
  ///
  /// In en, this message translates to:
  /// **'Keep this original long term'**
  String get versionKeepOriginal;

  /// No description provided for @versionUseOriginal.
  ///
  /// In en, this message translates to:
  /// **'Switch to this version'**
  String get versionUseOriginal;

  /// No description provided for @versionSwitchMessage.
  ///
  /// In en, this message translates to:
  /// **'The reading position will be saved and read-aloud stopped before switching. Each version has its own progress. Reopen existing readers afterward.'**
  String get versionSwitchMessage;

  /// No description provided for @versionClearOriginals.
  ///
  /// In en, this message translates to:
  /// **'Clear old originals'**
  String get versionClearOriginals;

  /// No description provided for @versionCleanupMessage.
  ///
  /// In en, this message translates to:
  /// **'Clear {count} originals to free about {size}. Review annotations in the new version first. Original annotations, quotes and migration history remain, but the full text of these versions and a complete update rollback will no longer be available. This cannot be undone.'**
  String versionCleanupMessage(int count, String size);

  /// No description provided for @versionOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'The operation did not complete. Close readers for this book, check the original, and reopen this page.'**
  String get versionOperationFailed;

  /// No description provided for @annotationMigrationChoose.
  ///
  /// In en, this message translates to:
  /// **'Create or migrate an annotation'**
  String get annotationMigrationChoose;

  /// No description provided for @annotationCreateNew.
  ///
  /// In en, this message translates to:
  /// **'Create new annotation'**
  String get annotationCreateNew;

  /// No description provided for @annotationMigrationPreview.
  ///
  /// In en, this message translates to:
  /// **'Confirm the new annotation position'**
  String get annotationMigrationPreview;

  /// No description provided for @annotationMigrationExplanation.
  ///
  /// In en, this message translates to:
  /// **'You selected this new position. The original annotation and quote will be preserved. Confirm to use this target; undo is available in the annotation menu.'**
  String get annotationMigrationExplanation;

  /// No description provided for @annotationOriginalQuote.
  ///
  /// In en, this message translates to:
  /// **'Original quote'**
  String get annotationOriginalQuote;

  /// No description provided for @annotationTargetQuote.
  ///
  /// In en, this message translates to:
  /// **'Target quote'**
  String get annotationTargetQuote;

  /// No description provided for @annotationConfirmMigration.
  ///
  /// In en, this message translates to:
  /// **'Confirm new position'**
  String get annotationConfirmMigration;

  /// No description provided for @annotationMigrationConfirmed.
  ///
  /// In en, this message translates to:
  /// **'New position confirmed; original quote retained'**
  String get annotationMigrationConfirmed;

  /// No description provided for @annotationUndoMigration.
  ///
  /// In en, this message translates to:
  /// **'Undo this migration'**
  String get annotationUndoMigration;

  /// No description provided for @annDifferencesTitle.
  ///
  /// In en, this message translates to:
  /// **'Review and migrate annotations'**
  String get annDifferencesTitle;

  /// No description provided for @annDifferencesExplanation.
  ///
  /// In en, this message translates to:
  /// **'Unique, unchanged selections are restored automatically. Changed or ambiguous selections need your review. Original annotations and quotes are retained.'**
  String get annDifferencesExplanation;

  /// No description provided for @annDifferencesProgress.
  ///
  /// In en, this message translates to:
  /// **'Checking annotations: {completed} / {total}'**
  String annDifferencesProgress(int completed, int total);

  /// No description provided for @annDifferencesSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving verified positions…'**
  String get annDifferencesSaving;

  /// No description provided for @annDifferencesSummary.
  ///
  /// In en, this message translates to:
  /// **'Restored: {restored} · Already valid: {valid} · Needs review: {pending} · Unable to locate: {missing}'**
  String annDifferencesSummary(
    int restored,
    int valid,
    int pending,
    int missing,
  );

  /// No description provided for @annDifferencesCancelled.
  ///
  /// In en, this message translates to:
  /// **'Analysis cancelled. No migration was saved.'**
  String get annDifferencesCancelled;

  /// No description provided for @annDifferencesRestored.
  ///
  /// In en, this message translates to:
  /// **'Automatically restored'**
  String get annDifferencesRestored;

  /// No description provided for @annDifferencesUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo this batch of automatic migrations'**
  String get annDifferencesUndo;

  /// No description provided for @annDifferencesUndone.
  ///
  /// In en, this message translates to:
  /// **'This batch was undone. Original annotations and migration history are retained.'**
  String get annDifferencesUndone;

  /// No description provided for @annDifferencesOpenReader.
  ///
  /// In en, this message translates to:
  /// **'Open latest version to select a new position'**
  String get annDifferencesOpenReader;

  /// No description provided for @annDifferencesManualHelp.
  ///
  /// In en, this message translates to:
  /// **'Select the new text in the reader, choose Highlight or Add note, then choose the original annotation and confirm the comparison.'**
  String get annDifferencesManualHelp;

  /// No description provided for @annDifferencesCurrentContext.
  ///
  /// In en, this message translates to:
  /// **'Current text for comparison'**
  String get annDifferencesCurrentContext;

  /// No description provided for @annDifferencesSourceQuote.
  ///
  /// In en, this message translates to:
  /// **'Quote in the source version'**
  String get annDifferencesSourceQuote;

  /// No description provided for @annDifferencesTruncated.
  ///
  /// In en, this message translates to:
  /// **'Excerpt shown. Open the latest version to review the full text.'**
  String get annDifferencesTruncated;

  /// No description provided for @annDifferencesChapterAmbiguous.
  ///
  /// In en, this message translates to:
  /// **'The corresponding chapter or page could not be determined uniquely.'**
  String get annDifferencesChapterAmbiguous;

  /// No description provided for @annDifferencesChanged.
  ///
  /// In en, this message translates to:
  /// **'The selection changed, was removed, or has more than one possible position.'**
  String get annDifferencesChanged;

  /// No description provided for @annDifferencesBudget.
  ///
  /// In en, this message translates to:
  /// **'This section needs manual review before its position can be confirmed.'**
  String get annDifferencesBudget;

  /// No description provided for @annDifferencesOrder.
  ///
  /// In en, this message translates to:
  /// **'The order of this selection changed across chapters or pages. Select a new range to confirm it.'**
  String get annDifferencesOrder;

  /// No description provided for @annDifferencesNone.
  ///
  /// In en, this message translates to:
  /// **'There are no annotations to migrate.'**
  String get annDifferencesNone;

  /// No description provided for @annDifferencesPreviousDecision.
  ///
  /// In en, this message translates to:
  /// **'A previous migration or undo is retained for this version. Select a new position to confirm another change.'**
  String get annDifferencesPreviousDecision;

  /// No description provided for @epubCfiTitle.
  ///
  /// In en, this message translates to:
  /// **'CFI location'**
  String get epubCfiTitle;

  /// No description provided for @epubCfiInput.
  ///
  /// In en, this message translates to:
  /// **'Paste EPUB CFI'**
  String get epubCfiInput;

  /// No description provided for @epubCfiValidate.
  ///
  /// In en, this message translates to:
  /// **'Validate and preview'**
  String get epubCfiValidate;

  /// No description provided for @epubCfiJump.
  ///
  /// In en, this message translates to:
  /// **'Go to this text'**
  String get epubCfiJump;

  /// No description provided for @epubCfiHint.
  ///
  /// In en, this message translates to:
  /// **'Verify that this text belongs to the intended book version before continuing.'**
  String get epubCfiHint;

  /// No description provided for @epubCfiFailure.
  ///
  /// In en, this message translates to:
  /// **'This location cannot be mapped reliably in the current book.'**
  String get epubCfiFailure;

  /// No description provided for @kavitaAddServer.
  ///
  /// In en, this message translates to:
  /// **'Add Kavita server'**
  String get kavitaAddServer;

  /// No description provided for @kavitaApiToken.
  ///
  /// In en, this message translates to:
  /// **'Auth Key'**
  String get kavitaApiToken;

  /// No description provided for @kavitaTokenHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter an Auth Key from Kavita user settings.'**
  String get kavitaTokenHelp;

  /// No description provided for @kavitaLibraries.
  ///
  /// In en, this message translates to:
  /// **'Libraries'**
  String get kavitaLibraries;

  /// No description provided for @kavitaSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the Kavita server.'**
  String get kavitaSaveFailed;

  /// No description provided for @kavitaTokenRequired.
  ///
  /// In en, this message translates to:
  /// **'Auth Key is required.'**
  String get kavitaTokenRequired;

  /// No description provided for @kavitaDuplicateServer.
  ///
  /// In en, this message translates to:
  /// **'This Kavita server already exists.'**
  String get kavitaDuplicateServer;

  /// No description provided for @kavitaDiscoveryOnly.
  ///
  /// In en, this message translates to:
  /// **'Choose an original file in a chapter to download and read locally.'**
  String get kavitaDiscoveryOnly;

  /// No description provided for @kavitaAuthenticationFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed. Check the Auth Key and library permissions, then retry.'**
  String get kavitaAuthenticationFailed;

  /// No description provided for @kavitaSearchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Search publication titles'**
  String get kavitaSearchPrompt;

  /// No description provided for @kavitaOriginalChanged.
  ///
  /// In en, this message translates to:
  /// **'The server original has changed. Existing reading records are preserved. Use an explicit version update.'**
  String get kavitaOriginalChanged;

  /// No description provided for @kavitaDownloadAndRead.
  ///
  /// In en, this message translates to:
  /// **'Download and read'**
  String get kavitaDownloadAndRead;

  /// No description provided for @kavitaDownloadDenied.
  ///
  /// In en, this message translates to:
  /// **'This account cannot download this file. Check the server download permission.'**
  String get kavitaDownloadDenied;

  /// Kavita server page-stream metadata; local progress takes precedence.
  ///
  /// In en, this message translates to:
  /// **'Online pages: {count} · Server position: {page}'**
  String kavitaPageStream(int count, String page);

  /// No description provided for @absEbookDownload.
  ///
  /// In en, this message translates to:
  /// **'Download companion ebook'**
  String get absEbookDownload;

  /// No description provided for @absEbookOpen.
  ///
  /// In en, this message translates to:
  /// **'Open companion ebook'**
  String get absEbookOpen;

  /// No description provided for @absEbookAudio.
  ///
  /// In en, this message translates to:
  /// **'Open audiobook'**
  String get absEbookAudio;

  /// No description provided for @absEbookRepair.
  ///
  /// In en, this message translates to:
  /// **'Local file missing. Download ebook again'**
  String get absEbookRepair;

  /// No description provided for @absEbookAbsent.
  ///
  /// In en, this message translates to:
  /// **'This item has no companion ebook.'**
  String get absEbookAbsent;

  /// No description provided for @absEbookUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Check the ebook format and file integrity.'**
  String get absEbookUnsupported;

  /// No description provided for @absEbookDenied.
  ///
  /// In en, this message translates to:
  /// **'Check your account and download permission.'**
  String get absEbookDenied;

  /// No description provided for @absEbookFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Check the connection and source, then retry.'**
  String get absEbookFailed;

  /// No description provided for @absSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync playback progress'**
  String get absSyncTitle;

  /// No description provided for @absSyncHelp.
  ///
  /// In en, this message translates to:
  /// **'Preview only reads the positions. Confirmation streams the entire audiobook again to verify its contents without saving another copy. Wi-Fi is recommended.'**
  String get absSyncHelp;

  /// No description provided for @absSyncPlaying.
  ///
  /// In en, this message translates to:
  /// **'End playback of this book before previewing progress.'**
  String get absSyncPlaying;

  /// No description provided for @absSyncUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Download the complete book and check that both copies have matching tracks, order and durations.'**
  String get absSyncUnsupported;

  /// No description provided for @absSyncChoose.
  ///
  /// In en, this message translates to:
  /// **'Positions differ. Choose which one to keep.'**
  String get absSyncChoose;

  /// No description provided for @absSyncEmpty.
  ///
  /// In en, this message translates to:
  /// **'No playback progress yet.'**
  String get absSyncEmpty;

  /// No description provided for @absSyncFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get absSyncFinished;

  /// No description provided for @absSyncVerify.
  ///
  /// In en, this message translates to:
  /// **'Verification will stream the entire audiobook again.'**
  String get absSyncVerify;

  /// No description provided for @kavitaSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync reading progress'**
  String get kavitaSyncTitle;

  /// No description provided for @kavitaSyncVerify.
  ///
  /// In en, this message translates to:
  /// **'Preview progress'**
  String get kavitaSyncVerify;

  /// No description provided for @kavitaSyncHelp.
  ///
  /// In en, this message translates to:
  /// **'Compare both positions, then choose a direction. Nothing syncs automatically. Verification temporarily downloads the original (up to 256 MiB).'**
  String get kavitaSyncHelp;

  /// No description provided for @kavitaSyncRace.
  ///
  /// In en, this message translates to:
  /// **'Other clients can still change the server position during confirmation.'**
  String get kavitaSyncRace;

  /// No description provided for @kavitaSyncLocal.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get kavitaSyncLocal;

  /// No description provided for @kavitaSyncRemote.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get kavitaSyncRemote;

  /// No description provided for @kavitaSyncNoLocal.
  ///
  /// In en, this message translates to:
  /// **'No saved position'**
  String get kavitaSyncNoLocal;

  /// No description provided for @kavitaSyncUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get kavitaSyncUnread;

  /// No description provided for @kavitaSyncComplete.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get kavitaSyncComplete;

  /// No description provided for @kavitaSyncUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload device position'**
  String get kavitaSyncUpload;

  /// No description provided for @kavitaSyncAdopt.
  ///
  /// In en, this message translates to:
  /// **'Use server position'**
  String get kavitaSyncAdopt;

  /// No description provided for @kavitaSyncUploadConfirm.
  ///
  /// In en, this message translates to:
  /// **'Replace the server position with the device position shown above? This may affect other clients.'**
  String get kavitaSyncUploadConfirm;

  /// No description provided for @kavitaSyncAdoptConfirm.
  ///
  /// In en, this message translates to:
  /// **'Replace this device’s saved position with the server position shown above?'**
  String get kavitaSyncAdoptConfirm;

  /// No description provided for @kavitaSyncFirst.
  ///
  /// In en, this message translates to:
  /// **'First sync: choose which position to keep.'**
  String get kavitaSyncFirst;

  /// No description provided for @kavitaSyncSame.
  ///
  /// In en, this message translates to:
  /// **'Both positions agree.'**
  String get kavitaSyncSame;

  /// No description provided for @kavitaSyncLocalChanged.
  ///
  /// In en, this message translates to:
  /// **'Only this device has changed since the last sync.'**
  String get kavitaSyncLocalChanged;

  /// No description provided for @kavitaSyncRemoteChanged.
  ///
  /// In en, this message translates to:
  /// **'Only the server has changed since the last sync.'**
  String get kavitaSyncRemoteChanged;

  /// No description provided for @kavitaSyncConflict.
  ///
  /// In en, this message translates to:
  /// **'Both positions changed. Choose which to keep.'**
  String get kavitaSyncConflict;

  /// No description provided for @kavitaSyncPending.
  ///
  /// In en, this message translates to:
  /// **'A previous upload was not confirmed. Preview again before choosing a direction; it will not retry automatically.'**
  String get kavitaSyncPending;

  /// No description provided for @kavitaSyncSuccess.
  ///
  /// In en, this message translates to:
  /// **'Progress synced.'**
  String get kavitaSyncSuccess;

  /// No description provided for @kavitaSyncChanged.
  ///
  /// In en, this message translates to:
  /// **'The source, original or progress changed. Preview again before confirming.'**
  String get kavitaSyncChanged;

  /// No description provided for @kavitaSyncUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This original cannot be mapped safely. Sync currently supports verified single-file CBZ and PDF chapters. EPUB positions remain on this device.'**
  String get kavitaSyncUnsupported;

  /// No description provided for @kavitaSyncFailure.
  ///
  /// In en, this message translates to:
  /// **'Could not verify the result. Saved device progress is retained. Reconnect and preview again; no upload will retry automatically.'**
  String get kavitaSyncFailure;

  /// No description provided for @kavitaSyncBefore.
  ///
  /// In en, this message translates to:
  /// **'Before the last confirmation'**
  String get kavitaSyncBefore;

  /// No description provided for @kavitaSyncPage.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {total}'**
  String kavitaSyncPage(int page, int total);

  /// No description provided for @kavitaSyncUnbound.
  ///
  /// In en, this message translates to:
  /// **'This online position has no verified original baseline. Download the original or use the server position before uploading.'**
  String get kavitaSyncUnbound;

  /// No description provided for @mansouMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Install and subscriptions'**
  String get mansouMaintenance;

  /// No description provided for @mansouInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed sources'**
  String get mansouInstalled;

  /// No description provided for @mansouAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available comic sources'**
  String get mansouAvailable;

  /// No description provided for @mansouSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get mansouSubscriptions;

  /// No description provided for @mansouImportRules.
  ///
  /// In en, this message translates to:
  /// **'Import novel JSON'**
  String get mansouImportRules;

  /// No description provided for @mansouInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get mansouInstall;

  /// No description provided for @mansouInstallVersion.
  ///
  /// In en, this message translates to:
  /// **'Install this version'**
  String get mansouInstallVersion;

  /// No description provided for @mansouRemoveSources.
  ///
  /// In en, this message translates to:
  /// **'Remove selected sources'**
  String get mansouRemoveSources;

  /// No description provided for @mansouSelectFiltered.
  ///
  /// In en, this message translates to:
  /// **'Select filtered results'**
  String get mansouSelectFiltered;

  /// No description provided for @mansouAddSubscription.
  ///
  /// In en, this message translates to:
  /// **'Add subscription'**
  String get mansouAddSubscription;

  /// No description provided for @mansouEditSubscription.
  ///
  /// In en, this message translates to:
  /// **'Edit subscription'**
  String get mansouEditSubscription;

  /// No description provided for @mansouRemoveSubscription.
  ///
  /// In en, this message translates to:
  /// **'Remove subscription'**
  String get mansouRemoveSubscription;

  /// No description provided for @mansouRefreshSubscription.
  ///
  /// In en, this message translates to:
  /// **'Refresh this subscription'**
  String get mansouRefreshSubscription;

  /// No description provided for @mansouSubscriptionName.
  ///
  /// In en, this message translates to:
  /// **'Subscription name'**
  String get mansouSubscriptionName;

  /// No description provided for @mansouSubscriptionUrl.
  ///
  /// In en, this message translates to:
  /// **'Subscription URL'**
  String get mansouSubscriptionUrl;

  /// No description provided for @mansouSubscriptionCdn.
  ///
  /// In en, this message translates to:
  /// **'Script CDN base URL (optional)'**
  String get mansouSubscriptionCdn;

  /// No description provided for @mansouSubscriptionEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable subscription'**
  String get mansouSubscriptionEnabled;

  /// No description provided for @mansouMaintenanceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Server: {server}\nTargets:\n{targets}'**
  String mansouMaintenanceConfirm(String server, String targets);

  /// No description provided for @mansouInstallWarning.
  ///
  /// In en, this message translates to:
  /// **'The plugin runs on this server. Install only sources you trust.'**
  String get mansouInstallWarning;

  /// No description provided for @mansouRemoteRemoveWarning.
  ///
  /// In en, this message translates to:
  /// **'Removes sources from this server and affects other clients. Imported local books and reading positions are retained. Busy downloads or built-in sources may prevent removal.'**
  String get mansouRemoteRemoveWarning;

  /// No description provided for @mansouComicSubscriptionRemoveWarning.
  ///
  /// In en, this message translates to:
  /// **'Removes this index subscription. Installed plugins remain on the server.'**
  String get mansouComicSubscriptionRemoveWarning;

  /// No description provided for @mansouNovelSubscriptionRemoveWarning.
  ///
  /// In en, this message translates to:
  /// **'Removes this subscription and its rules from the server. Imported local books and positions are retained.'**
  String get mansouNovelSubscriptionRemoveWarning;

  /// No description provided for @mansouNovelRefreshWarning.
  ///
  /// In en, this message translates to:
  /// **'Updates this subscription’s server rules. Rules missing from the new index may be removed. Imported local books remain available.'**
  String get mansouNovelRefreshWarning;

  /// No description provided for @mansouMutationUnknown.
  ///
  /// In en, this message translates to:
  /// **'The result could not be confirmed. Refresh to check the server before trying again; nothing retries automatically.'**
  String get mansouMutationUnknown;

  /// No description provided for @mansouOperationComplete.
  ///
  /// In en, this message translates to:
  /// **'Server operation completed.'**
  String get mansouOperationComplete;

  /// No description provided for @mansouMaintenanceLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load current server state. The previous list is retained; refresh before making changes.'**
  String get mansouMaintenanceLoadFailed;

  /// No description provided for @mansouBuiltinProtected.
  ///
  /// In en, this message translates to:
  /// **'Built-in source: disable it instead of removing it.'**
  String get mansouBuiltinProtected;

  /// No description provided for @mansouDownloadBusy.
  ///
  /// In en, this message translates to:
  /// **'Pause or cancel this source’s server downloads before removal.'**
  String get mansouDownloadBusy;

  /// No description provided for @mansouInvalidOperation.
  ///
  /// In en, this message translates to:
  /// **'The server rejected these parameters or this source state.'**
  String get mansouInvalidOperation;

  /// No description provided for @mansouUnsupportedRule.
  ///
  /// In en, this message translates to:
  /// **'These rules are not supported by the server.'**
  String get mansouUnsupportedRule;

  /// No description provided for @mansouSourceMissing.
  ///
  /// In en, this message translates to:
  /// **'This source or subscription no longer exists. Refresh the list.'**
  String get mansouSourceMissing;

  /// No description provided for @mansouImportSummary.
  ///
  /// In en, this message translates to:
  /// **'{imported} imported; {rejected} rejected.'**
  String mansouImportSummary(int imported, int rejected);

  /// No description provided for @mansouRuleBrowser.
  ///
  /// In en, this message translates to:
  /// **'Browser-dependent download rules are unsupported.'**
  String get mansouRuleBrowser;

  /// No description provided for @mansouRuleMissingDownload.
  ///
  /// In en, this message translates to:
  /// **'Required download rules are missing.'**
  String get mansouRuleMissingDownload;

  /// No description provided for @mansouRuleUnsupportedDownload.
  ///
  /// In en, this message translates to:
  /// **'Download rules are unsupported.'**
  String get mansouRuleUnsupportedDownload;

  /// No description provided for @mansouRulesJson.
  ///
  /// In en, this message translates to:
  /// **'Novel rules JSON (up to 8 MiB)'**
  String get mansouRulesJson;

  /// No description provided for @mansouSubscriptionIssue.
  ///
  /// In en, this message translates to:
  /// **'This subscription reports an index or rule warning. Preview its sources and refresh explicitly.'**
  String get mansouSubscriptionIssue;

  /// No description provided for @mansouNoUpdates.
  ///
  /// In en, this message translates to:
  /// **'Already at this version'**
  String get mansouNoUpdates;

  /// No description provided for @mansouVersionDetails.
  ///
  /// In en, this message translates to:
  /// **'Available: {available} · Installed: {installed}'**
  String mansouVersionDetails(String available, String installed);

  /// No description provided for @mansouSourceCount.
  ///
  /// In en, this message translates to:
  /// **'{count} sources'**
  String mansouSourceCount(int count);

  /// No description provided for @mansouSourceAccount.
  ///
  /// In en, this message translates to:
  /// **'Source account'**
  String get mansouSourceAccount;

  /// No description provided for @mansouAccountShared.
  ///
  /// In en, this message translates to:
  /// **'This source account is shared on this Mansou server, separate from its API token. Changes affect other clients. Passwords and Cookie values are not saved on this device; the server may store them. Confirm that its sensitive storage is encrypted.'**
  String get mansouAccountShared;

  /// No description provided for @mansouSourceLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign in to source'**
  String get mansouSourceLogin;

  /// No description provided for @mansouSourceLogout.
  ///
  /// In en, this message translates to:
  /// **'Sign out and clear session'**
  String get mansouSourceLogout;

  /// No description provided for @mansouSourceLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in to this source'**
  String get mansouSourceLoggedIn;

  /// No description provided for @mansouSourceLoggedOut.
  ///
  /// In en, this message translates to:
  /// **'Not signed in to this source'**
  String get mansouSourceLoggedOut;

  /// No description provided for @mansouLoginMethod.
  ///
  /// In en, this message translates to:
  /// **'Sign-in method'**
  String get mansouLoginMethod;

  /// No description provided for @mansouPasswordLogin.
  ///
  /// In en, this message translates to:
  /// **'Username and password'**
  String get mansouPasswordLogin;

  /// No description provided for @mansouCookieLogin.
  ///
  /// In en, this message translates to:
  /// **'Cookie sign-in'**
  String get mansouCookieLogin;

  /// No description provided for @mansouLoginUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This source provides no usable sign-in method.'**
  String get mansouLoginUnsupported;

  /// No description provided for @mansouWebviewUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Interactive web sign-in is not supported for this source.'**
  String get mansouWebviewUnsupported;

  /// No description provided for @mansouAccountFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get mansouAccountFieldRequired;

  /// No description provided for @mansouSourceLoginFailed.
  ///
  /// In en, this message translates to:
  /// **'Source sign-in failed. Check your inputs or the source service.'**
  String get mansouSourceLoginFailed;

  /// No description provided for @mansouAccountStateUnknown.
  ///
  /// In en, this message translates to:
  /// **'Source account state is unknown. Refresh before retrying.'**
  String get mansouAccountStateUnknown;

  /// No description provided for @mansouAccountQuota.
  ///
  /// In en, this message translates to:
  /// **'Today: {used} / {limit} used, {remaining} remaining'**
  String mansouAccountQuota(int used, int limit, int remaining);

  /// No description provided for @mansouSourceCookies.
  ///
  /// In en, this message translates to:
  /// **'Cookie management'**
  String get mansouSourceCookies;

  /// No description provided for @mansouCookieMetadataOnly.
  ///
  /// In en, this message translates to:
  /// **'Only Cookie names and domains are shown. Clearing Cookies does not sign out the source account.'**
  String get mansouCookieMetadataOnly;

  /// No description provided for @mansouCookieUrl.
  ///
  /// In en, this message translates to:
  /// **'Website address for these Cookies'**
  String get mansouCookieUrl;

  /// No description provided for @mansouCookieText.
  ///
  /// In en, this message translates to:
  /// **'Cookie content'**
  String get mansouCookieText;

  /// No description provided for @mansouNoCookies.
  ///
  /// In en, this message translates to:
  /// **'No saved Cookies.'**
  String get mansouNoCookies;

  /// No description provided for @mansouImportCookies.
  ///
  /// In en, this message translates to:
  /// **'Import Cookies'**
  String get mansouImportCookies;

  /// No description provided for @mansouClearCookies.
  ///
  /// In en, this message translates to:
  /// **'Clear Cookies'**
  String get mansouClearCookies;

  /// No description provided for @mansouSourceSettings.
  ///
  /// In en, this message translates to:
  /// **'Source settings'**
  String get mansouSourceSettings;

  /// No description provided for @mansouResetSettings.
  ///
  /// In en, this message translates to:
  /// **'Restore source defaults'**
  String get mansouResetSettings;

  /// No description provided for @mansouRunSetting.
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get mansouRunSetting;

  /// No description provided for @mansouNoSettings.
  ///
  /// In en, this message translates to:
  /// **'This source has no configurable settings.'**
  String get mansouNoSettings;

  /// No description provided for @mansouSettingsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Source settings validation failed. Check your inputs.'**
  String get mansouSettingsInvalid;

  /// No description provided for @mansouSettingExpired.
  ///
  /// In en, this message translates to:
  /// **'This confirmation has expired. Run the source action again.'**
  String get mansouSettingExpired;

  /// No description provided for @mansouAccountRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Source account request failed.'**
  String get mansouAccountRequestFailed;

  /// No description provided for @pluginSource.
  ///
  /// In en, this message translates to:
  /// **'Source plugin'**
  String get pluginSource;

  /// No description provided for @pluginImport.
  ///
  /// In en, this message translates to:
  /// **'Choose plugin JSON'**
  String get pluginImport;

  /// No description provided for @pluginDefinition.
  ///
  /// In en, this message translates to:
  /// **'Plugin definition'**
  String get pluginDefinition;

  /// No description provided for @pluginPermissions.
  ///
  /// In en, this message translates to:
  /// **'Confirm plugin permissions'**
  String get pluginPermissions;

  /// No description provided for @pluginPermissionHelp.
  ///
  /// In en, this message translates to:
  /// **'Only install definitions you trust. These servers may receive catalog requests; only the connection server receives its Bearer Token. Scripts and redirects are not supported. Updating requires a newer version of the same plugin.'**
  String get pluginPermissionHelp;

  /// No description provided for @pluginInvalid.
  ///
  /// In en, this message translates to:
  /// **'Unable to save plugin. Check the definition, permissions, version and credentials.'**
  String get pluginInvalid;

  /// No description provided for @pluginAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed. Edit the connection credentials and retry.'**
  String get pluginAuthFailed;

  /// No description provided for @davAddress.
  ///
  /// In en, this message translates to:
  /// **'HTTPS directory URL'**
  String get davAddress;

  /// No description provided for @davInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an HTTPS directory URL without credentials, query or fragment.'**
  String get davInvalid;

  /// No description provided for @davHelp.
  ///
  /// In en, this message translates to:
  /// **'Use your account and password or app password. Read-only access requires a trusted certificate. Redirects are blocked.'**
  String get davHelp;

  /// No description provided for @davUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Connection failed. Check the directory URL, certificate and network.'**
  String get davUnavailable;

  /// No description provided for @smbShare.
  ///
  /// In en, this message translates to:
  /// **'SMB network share'**
  String get smbShare;

  /// No description provided for @smbHost.
  ///
  /// In en, this message translates to:
  /// **'Server name or IPv4 address'**
  String get smbHost;

  /// No description provided for @smbShareName.
  ///
  /// In en, this message translates to:
  /// **'Share name'**
  String get smbShareName;

  /// No description provided for @smbLegacy.
  ///
  /// In en, this message translates to:
  /// **'Use SMB 2.1 signing'**
  String get smbLegacy;

  /// No description provided for @smbLegacyHelp.
  ///
  /// In en, this message translates to:
  /// **'Traffic is signed but not encrypted. Use only on a trusted network.'**
  String get smbLegacyHelp;

  /// No description provided for @smbEncrypted.
  ///
  /// In en, this message translates to:
  /// **'Requires SMB 3 encryption. No automatic downgrade.'**
  String get smbEncrypted;

  /// No description provided for @smbCredentials.
  ///
  /// In en, this message translates to:
  /// **'Check the account, password and share permissions.'**
  String get smbCredentials;

  /// No description provided for @smbUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Cannot connect. Check the server, share, network and SMB mode.'**
  String get smbUnavailable;

  /// No description provided for @smbChanged.
  ///
  /// In en, this message translates to:
  /// **'The file or share changed. Refresh and check the original before retrying.'**
  String get smbChanged;

  /// No description provided for @smbInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a server and a single share name without a path.'**
  String get smbInvalid;

  /// No description provided for @smbDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This share is already configured. Edit it in Sources.'**
  String get smbDuplicate;

  /// No description provided for @smbEmpty.
  ///
  /// In en, this message translates to:
  /// **'No folders or supported files here.'**
  String get smbEmpty;

  /// No description provided for @smbSpace.
  ///
  /// In en, this message translates to:
  /// **'Not enough space for the download and library copy.'**
  String get smbSpace;

  /// No description provided for @smbImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Download or import failed. Check the file and retry.'**
  String get smbImportFailed;

  /// No description provided for @smbReady.
  ///
  /// In en, this message translates to:
  /// **'Available offline in your library'**
  String get smbReady;

  /// No description provided for @smbReenter.
  ///
  /// In en, this message translates to:
  /// **'Enter the account and password again to update this share.'**
  String get smbReenter;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

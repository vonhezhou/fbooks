export 'package:fbooks/data/reader/epub_media_controller.dart' show desktopVideoOutput;
import 'package:fbooks/data/reader/epub_media_controller.dart';
import 'package:fbooks/application/webdav/highlight_sync.dart';
import 'package:fbooks/data/persistence/webdav_highlight_store.dart';
import 'package:fbooks/application/webdav/bookmark_sync.dart';
import 'package:fbooks/data/persistence/webdav_bookmark_store.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/application/webdav/progress_profile.dart';
import 'package:fbooks/data/persistence/epub_progress_store.dart';
import 'package:fbooks/data/webdav/webdav_progress.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_sessions.dart';
import 'package:fbooks/data/audiobookshelf/shared_preferences_listening_store.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_ebook.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_progress_sync.dart';
import 'package:fbooks/data/kavita/kavita_original_files.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/remote_files/remote_file_importer.dart';
import 'package:fbooks/data/smb/native_smb_client.dart';
import 'package:fbooks/data/remote_files/remote_cbz.dart';
import 'package:fbooks/data/remote_files/remote_comic_reader.dart';
import 'package:fbooks/data/webdav/local_progress_pages.dart';
import 'package:fbooks/data/webdav/webdav_client.dart';
import 'package:fbooks/data/remote_files/secure_file_credentials.dart';
import 'package:fbooks/application/plugins/plugin_source_manager.dart';
import 'package:fbooks/data/plugins/http_plugin_catalog.dart';
import 'package:fbooks/data/plugins/local_plugin_importer.dart';
import 'package:fbooks/data/plugins/secure_plugin_token_repository.dart';
import 'package:fbooks/application/mansou/mansou_source_settings.dart';
import 'package:fbooks/data/mansou/http_mansou_source_settings.dart';
import 'package:fbooks/application/mansou/mansou_source_account.dart';
import 'package:fbooks/data/mansou/http_mansou_source_account.dart';
import 'package:fbooks/application/kavita/kavita_progress_sync.dart';
import 'package:fbooks/data/kavita/kavita_progress_target_resolver.dart';
import 'package:fbooks/data/persistence/drift_kavita_sync_store.dart';
import 'package:fbooks/data/kavita/local_kavita_importer.dart';
import 'package:fbooks/data/kavita/kavita_comic_session.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/kavita/kavita_source_manager.dart';
import 'package:fbooks/data/kavita/http_kavita_client.dart';
import 'package:fbooks/data/kavita/secure_kavita_token_repository.dart';
import 'package:fbooks/data/sources/kavita_source_catalog.dart';
import 'package:fbooks/application/reader/annotation_cfi_export.dart';
import 'package:fbooks/application/reader/epub_cfi_mapping.dart';
import 'package:fbooks/application/reader/kf8_preview.dart';
import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/data/reader/local_epub_original.dart';
import 'package:fbooks/data/reader/local_epub_cfi_mapping.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/application/library/annotation_difference_migration.dart';
import 'package:fbooks/application/reader/annotation_difference_source.dart';
import 'package:fbooks/data/reader/local_annotation_difference_source.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';
import 'package:fbooks/data/storage/publication_version_files.dart';
import 'package:fbooks/data/reader/publication_version_structure.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/application/audio/audio_book_batch_importer.dart';
import 'package:fbooks/domain/audio/audio_organization_repository.dart';
import 'package:fbooks/data/audio/drift_audio_organization_repository.dart';
import 'package:fbooks/application/audio/audio_metadata_refresh.dart';
import 'package:fbooks/application/audio/audio_metadata.dart';
import 'package:fbooks/application/audio/audio_publication_importer.dart';
import 'package:fbooks/data/audio/embedded_audio_metadata_reader.dart';
import 'package:fbooks/data/transfers/disk_capacity.dart';
import 'package:fbooks/application/transfers/wifi_import_worker.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';
import 'package:fbooks/application/transfers/tracked_downloads.dart';

import 'dart:typed_data';

import 'package:fbooks/application/opds/opds_url_credentials.dart';
import 'package:fbooks/data/persistence/opds_credential_migration.dart';

import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_comic_subscriptions.dart';
import 'package:fbooks/application/mansou/mansou_source_maintenance.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/data/reader/converting_flow_reading_session.dart';
import 'package:fbooks/data/mansou/http_mansou_source_administration.dart';
import 'package:fbooks/data/mansou/http_mansou_comic_subscriptions.dart';
import 'package:fbooks/data/mansou/http_mansou_source_maintenance.dart';
import 'package:fbooks/data/import/image_folder_picker.dart';
import 'package:fbooks/application/library/publication_file_actions.dart';
import 'package:fbooks/data/library/local_publication_file_exporter.dart';
import 'package:fbooks/data/library/platform_publication_file_actions.dart';
import 'package:fbooks/domain/publication/publication_metadata_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_metadata_repository.dart';
import 'package:fbooks/data/import/android_document_folder_picker.dart';
import 'package:fbooks/data/import/ios_document_folder_picker.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_client.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_source_manager.dart';
import 'package:fbooks/data/audiobookshelf/http_audiobookshelf_client.dart';
import 'package:fbooks/data/audiobookshelf/local_audiobookshelf_importer.dart';
import 'package:fbooks/data/audiobookshelf/secure_audiobookshelf_token_repository.dart';
import 'package:fbooks/application/audio/audio_publication_tracks.dart';
import 'package:fbooks/data/audio/audio_publication_inspector.dart';
import 'package:fbooks/application/audio/media_overlay_controller.dart';
import 'package:fbooks/data/audio/shared_preferences_media_overlay_progress.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:path_provider/path_provider.dart';
import 'package:logging/logging.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/epub_book_opener.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/application/audio/audio_controller.dart';
import 'package:fbooks/application/audio/local_audio_importer.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/data/audio/just_audio_engine.dart';
import 'package:fbooks/data/audio/file_picker_audio_picker.dart';
import 'package:fbooks/data/audio/shared_preferences_audio_selection.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/audio/audio_chapter.dart';
import 'package:fbooks/data/audio/mp4_audio_chapter_reader.dart';
import 'package:fbooks/domain/reading/reader_hardware_keys.dart';
import 'package:fbooks/data/reader/platform_reader_hardware_keys.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/data/import/local_wifi_transfer.dart';
import 'package:fbooks/domain/speech/mimo_api_key_store.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/data/speech/shared_preferences_speech_repository.dart';
import 'package:fbooks/data/speech/edge_speech_engine.dart';
import 'package:fbooks/data/speech/flow_speech_engine.dart';
import 'package:fbooks/data/speech/secure_mimo_api_key_store.dart';
import 'package:fbooks/data/speech/system_speech_engine.dart';
import 'package:fbooks/data/speech/system_speech_media.dart';

import 'dart:async';

import 'dart:io';

import 'package:fbooks/application/library/publication_url_importer.dart';
import 'package:fbooks/data/import/http_publication_url_importer.dart';

import 'package:fbooks/data/import/file_shared_publication_identity.dart';
import 'package:fbooks/application/library/publication_import_coordinator.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/features/library/presentation/library_navigation.dart';
import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/data/import/desktop_publication_drop_importer.dart';

import 'package:fbooks/data/reader/mobi_publication_inspector.dart';
import 'package:fbooks/data/reader/fb2_publication_inspector.dart';
import 'package:fbooks/data/import/file_picker_document_folder_picker.dart';
import 'package:fbooks/data/import/local_document_asset_writer.dart';
import 'package:fbooks/data/reader/local_document_publication_inspector.dart';
import 'package:fbooks/data/preferences/shared_preferences_page_reading_override_repository.dart';
import 'package:fbooks/domain/reading/reading_preference_override_repository.dart';
import 'package:fbooks/application/statistics/reading_statistics_clock.dart';
import 'package:fbooks/application/statistics/reading_statistics_writer.dart';
import 'package:fbooks/application/statistics/reading_statistics_coordinator.dart';
import 'package:fbooks/domain/statistics/reading_statistics.dart';
import 'package:fbooks/data/statistics/drift_reading_statistics_repository.dart';
import 'package:fbooks/data/preferences/shared_preferences_reading_statistics_repository.dart';
import 'package:fbooks/domain/reading/reader_assistance_preferences.dart';
import 'package:fbooks/data/preferences/shared_preferences_reader_assistance_repository.dart';
import 'package:fbooks/application/backup/library_backup.dart';
import 'package:fbooks/application/backup/remote_backup.dart';
import 'package:fbooks/data/webdav/webdav_backup.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/data/backup/platform_backup_file_exchange.dart';

import 'package:fbooks/data/preferences/shared_preferences_text_reading_override_repository.dart';

import 'package:fbooks/domain/reading/reader_font.dart';
import 'package:fbooks/data/fonts/local_reader_font_repository.dart';

import 'package:fbooks/application/reader/reading_annotation_export.dart';
import 'package:fbooks/data/reader/file_picker_annotation_export_writer.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/application/reader/flow_annotation_evidence_reader.dart';
import 'package:fbooks/data/reader/pdf_reading_source.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/data/persistence/drift_reading_bookmark_repository.dart';
import 'package:fbooks/data/reader/pdf_book_search_source.dart';
import 'package:fbooks/application/reader/book_text_search.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/sources/search_scope_repository.dart';
import 'package:fbooks/application/sources/search_history_repository.dart';
import 'package:fbooks/data/sources/shared_preferences_search_history_repository.dart';
import 'package:fbooks/data/sources/shared_preferences_search_scope_repository.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/data/sources/http_opds_source_catalog.dart';
import 'package:fbooks/data/sources/audiobookshelf_source_catalog.dart';
import 'package:fbooks/data/sources/local_library_catalog.dart';
import 'package:fbooks/application/sources/source_catalog_registry.dart';
import 'package:fbooks/data/sources/mansou_reading_sessions.dart';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_download_importer.dart';
import 'package:fbooks/application/mansou/mansou_source_manager.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/data/mansou/http_mansou_client.dart';
import 'package:fbooks/data/mansou/secure_mansou_token_repository.dart';
import 'package:fbooks/application/opds/opds_source_manager.dart';
import 'package:fbooks/domain/library/library_source.dart';

import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:fbooks/data/preferences/shared_preferences_reader_display_preferences_repository.dart';

import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';
import 'package:fbooks/data/preferences/shared_preferences_pdf_reading_preferences_repository.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';
import 'package:fbooks/application/library/library_publication_remover.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/opds/opds_catalog_request.dart';
import 'package:fbooks/application/opds/opds_credentials_repository.dart';
import 'package:fbooks/application/opds/opds_acquisition_importer.dart';
import 'package:fbooks/application/opds/opds_catalog_client.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/publication_content_info.dart';
import 'package:fbooks/app/window/window_controller.dart';
import 'package:fbooks/data/import/file_picker_local_publication_picker.dart';
import 'package:fbooks/data/preferences/shared_preferences_comic_reading_preferences_repository.dart';
import 'package:fbooks/data/preferences/shared_preferences_comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/data/preferences/shared_preferences_text_reading_preferences_repository.dart';
import 'package:fbooks/data/preferences/shared_preferences_app_settings_repository.dart';
import 'package:fbooks/data/preferences/secure_opds_credentials_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_book_collection_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/opds/http_opds_catalog_client.dart';
import 'package:fbooks/data/opds/http_remote_asset_fetcher.dart';
import 'package:fbooks/data/reader/archive_comic_reader_session.dart';
import 'package:fbooks/data/reader/archive_comic_publication_inspector.dart';
import 'package:fbooks/data/reader/epub_publication_inspector.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/data/reader/local_svg_image.dart';
import 'package:fbooks/data/reader/pdf_publication_inspector.dart';
import 'package:fbooks/data/reader/text_publication_inspector.dart';
import 'package:fbooks/data/storage/managed_asset_store.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/collection/book_collection_repository.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences_repository.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/domain/reading/text_reading_preferences_repository.dart';
import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:fbooks/domain/settings/app_settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:pdfrx/pdfrx.dart';

final appLogDirectoryProvider = Provider<String?>((ref) => null);

final appWindowControllerProvider = Provider<AppWindowController>((ref) {
  final controller = NoopWindowController();
  ref.onDispose(controller.dispose);
  return controller;
});

final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  final credentials = ref.watch(opdsCredentialsRepositoryProvider);
  final searchScope = ref.watch(searchScopeRepositoryProvider);
  final database = LocalDatabase(
    prepareSources: (database) => migrateLegacyOpdsCredentials(
      database,
      credentials: credentials,
      searchScope: searchScope,
    ),
  );
  ref.onDispose(database.close);
  return database;
});

final publicationRepositoryProvider = Provider<PublicationRepository>((ref) {
  return DriftPublicationRepository(ref.watch(localDatabaseProvider));
});

final publicationMetadataRepositoryProvider =
    Provider<PublicationMetadataRepository>(
      (ref) =>
          DriftPublicationMetadataRepository(ref.watch(localDatabaseProvider)),
    );

final publicationFileExporterProvider = Provider<PublicationFileExporter>(
  (ref) => LocalPublicationFileExporter(),
);
final publicationFilePlatformProvider = Provider<PublicationFilePlatform>(
  (ref) => PlatformPublicationFileActions(),
);
final publicationFileActionsProvider = Provider<PublicationFileActions>(
  (ref) => PublicationFileActions(
    publications: ref.watch(publicationRepositoryProvider),
    tracks: ref.watch(audioTrackRepositoryProvider),
    exporter: ref.watch(publicationFileExporterProvider),
  ),
);

final librarySourceRepositoryProvider = Provider<LibrarySourceRepository>(
  (ref) => DriftLibrarySourceRepository(ref.watch(localDatabaseProvider)),
);

final librarySourcesProvider = FutureProvider<List<LibrarySource>>((ref) {
  return ref.watch(librarySourceRepositoryProvider).listSources();
});

final opdsSourceManagerProvider = Provider<OpdsSourceManager>((ref) {
  return OpdsSourceManager(
    ref.watch(librarySourceRepositoryProvider),
    ref.watch(opdsCredentialsRepositoryProvider),
    ref.watch(publicationRepositoryProvider),
  );
});

final mansouHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final mansouClientProvider = Provider<MansouClient>((ref) {
  return HttpMansouClient(ref.watch(mansouHttpClientProvider));
});

final mansouCatalogProvider = Provider<HttpMansouCatalog>(
  (ref) => HttpMansouCatalog(
    ref.watch(mansouHttpClientProvider),
    ref.watch(mansouTokenRepositoryProvider),
  ),
);

final smbClientProvider = Provider<RemoteFileClient>(
  (ref) => NativeSmbClient(),
);
final smbCredentialsProvider = Provider<MansouTokenRepository>(
  (ref) => SecureFileCredentials('smb'),
);
final webdavClientProvider = Provider<RemoteFileClient>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return WebdavClient(client);
});
final webdavCredentialsProvider = Provider<MansouTokenRepository>(
  (ref) => SecureFileCredentials('webdav'),
);
final remoteFileSourcesProvider =
    Provider.family<RemoteFileSources, LibrarySourceKind>(
      (ref, kind) => RemoteFileSources(
        kind: kind,
        ref.watch(librarySourceRepositoryProvider),
        ref.watch(
          kind == LibrarySourceKind.smb
              ? smbCredentialsProvider
              : webdavCredentialsProvider,
        ),
        ref.watch(
          kind == LibrarySourceKind.smb
              ? smbClientProvider
              : webdavClientProvider,
        ),
      ),
    );
final remotePageCacheProvider = Provider<RemotePageCache>(
  (ref) => RemotePageCache(
    () async => Directory(
      '${(await getTemporaryDirectory()).path}/fbooks/remote-pages',
    ),
  ),
);
final remoteComicReaderProvider =
    Provider.family<RemoteComicReader, LibrarySourceKind>(
      (ref, kind) => RemoteComicReader(
        ref.watch(remoteFileSourcesProvider(kind)),
        ref.watch(publicationRepositoryProvider),
        ref.watch(publicationImportCoordinatorProvider),
        ref.watch(comicArchiveFileNameEncodingRepositoryProvider),
        ref.watch(remotePageCacheProvider),
      ),
    );
final remoteFileImporterProvider =
    Provider.family<RemoteFileImporter, LibrarySourceKind>(
      (ref, kind) => RemoteFileImporter(
        ref.watch(remoteFileSourcesProvider(kind)),
        ref.watch(managedFileImportProvider),
        comicDigest: RemoteCbz.localDigest,
      ),
    );
final managedFileImportProvider = Provider<ManagedFileImport>(
  (ref) => ManagedFileImport(
    validate: validateDownloadedOriginal,
    books: ref.watch(publicationRepositoryProvider),
    importer: ref.watch(localPublicationImporterProvider),
    repairer: ref.watch(localPublicationRepairerProvider),
    identity: const FileSharedPublicationIdentity(),
    coordinator: ref.watch(publicationImportCoordinatorProvider),
    freeBytes: ref.watch(availableStorageBytesProvider),
  ),
);
final kavitaTokenRepositoryProvider = Provider<MansouTokenRepository>(
  (ref) => SecureKavitaTokenRepository(),
);
final kavitaClientProvider = Provider<KavitaClient>(
  (ref) => HttpKavitaClient(
    ref.watch(mansouHttpClientProvider),
    ref.watch(kavitaTokenRepositoryProvider),
  ),
);
final kavitaSourceManagerProvider = Provider<KavitaSourceManager>(
  (ref) => KavitaSourceManager(
    ref.watch(librarySourceRepositoryProvider),
    ref.watch(kavitaTokenRepositoryProvider),
    ref.watch(publicationRepositoryProvider),
  ),
);
final kavitaImporterProvider = Provider<KavitaImporter>(
  (ref) => LocalKavitaImporter(
    client: ref.watch(kavitaClientProvider),
    database: ref.watch(localDatabaseProvider),
    publications: ref.watch(publicationRepositoryProvider),
    assets: ref.watch(managedAssetStoreProvider),
    versions: ref.watch(publicationVersionRepositoryProvider),
    versionFiles: ref.watch(publicationVersionsProvider).files,
    inspector: ref.watch(publicationFormatInspectorProvider),
    covers: ref.watch(publicationCoverStoreProvider),
  ),
);

final kavitaCoverBytesProvider = FutureProvider.autoDispose
    .family<Uint8List, ({LibrarySource source, Uri location})>((ref, request) {
      final cancellation = MansouImportCancellation();
      ref.onDispose(() => cancellation.isCancelled = true);
      return ref
          .watch(kavitaClientProvider)
          .cover(request.source, request.location, cancellation);
    }, retry: (_, _) => null);

final audiobookshelfTokenRepositoryProvider = Provider<MansouTokenRepository>(
  (ref) => SecureAudiobookshelfTokenRepository(),
);
final audiobookshelfClientProvider = Provider<HttpAudiobookshelfClient>(
  (ref) => HttpAudiobookshelfClient(
    ref.watch(mansouHttpClientProvider),
    ref.watch(audiobookshelfTokenRepositoryProvider),
  ),
);
final audiobookshelfSessionsProvider = Provider<AudiobookshelfSessions>((ref) {
  final sessions = AudiobookshelfSessions(
    SharedPreferencesListeningStore(),
    ref.watch(publicationRepositoryProvider),
    ref.watch(audioTrackRepositoryProvider),
    ref.watch(audiobookshelfClientProvider),
  );
  ref.onDispose(sessions.dispose);
  return sessions;
});
final audiobookshelfSourceManagerProvider =
    Provider<AudiobookshelfSourceManager>(
      (ref) => AudiobookshelfSourceManager(
        ref.watch(librarySourceRepositoryProvider),
        ref.watch(audiobookshelfTokenRepositoryProvider),
        ref.watch(publicationRepositoryProvider),
        sessions: ref.watch(audiobookshelfSessionsProvider),
      ),
    );
final audiobookshelfEbooksProvider = Provider<AudiobookshelfEbooks>(
  (ref) => AudiobookshelfEbooks(
    ref.watch(managedFileImportProvider),
    ref.watch(audiobookshelfClientProvider),
  ),
);
final audiobookshelfProgressSyncProvider = Provider<AudiobookshelfProgressSync>(
  (ref) {
    final database = ref.watch(localDatabaseProvider);
    return AudiobookshelfProgressSync(
      inspector: ref.watch(audioFileInspectorProvider),
      books: ref.watch(publicationRepositoryProvider),
      tracks: ref.watch(audioTrackRepositoryProvider),
      client: ref.watch(audiobookshelfClientProvider),
      transaction: (action) => database.transaction(action),
      playerOpen: (id) async {
        final controller = ref.read(audioControllerProvider);
        await controller.initialize();
        return controller.state.track?.publicationId == id;
      },
    );
  },
);
final audiobookshelfImporterProvider = Provider<AudiobookshelfImporter>(
  (ref) => LocalAudiobookshelfImporter(
    client: ref.watch(audiobookshelfClientProvider),
    database: ref.watch(localDatabaseProvider),
    publications: ref.watch(publicationRepositoryProvider),
    tracks: ref.watch(audioTrackRepositoryProvider),
    assets: ref.watch(managedAssetStoreProvider),
    inspector: ref.watch(audioFileInspectorProvider),
    metadataReader: ref.watch(audioMetadataReaderProvider),
    covers: ref.watch(publicationCoverStoreProvider),
  ),
);

final mansouSourceSettingsClientProvider = Provider<MansouSourceSettingsClient>(
  (ref) => HttpMansouSourceSettings(ref.watch(mansouCatalogProvider)),
);

final mansouSourceAccountClientProvider = Provider<MansouSourceAccountClient>(
  (ref) => HttpMansouSourceAccount(ref.watch(mansouCatalogProvider)),
);

final mansouSourceAdministrationClientProvider =
    Provider<MansouSourceAdministrationClient>(
      (ref) => HttpMansouSourceAdministration(ref.watch(mansouCatalogProvider)),
    );
final mansouComicSubscriptionsClientProvider =
    Provider<MansouComicSubscriptionsClient>(
      (ref) => HttpMansouComicSubscriptions(ref.watch(mansouCatalogProvider)),
    );
final mansouSourceMaintenanceClientProvider =
    Provider<MansouSourceMaintenanceClient>(
      (ref) => HttpMansouSourceMaintenance(
        ref.watch(mansouCatalogProvider),
        ref.watch(mansouComicSubscriptionsClientProvider),
      ),
    );
final mansouSourceMaintenanceProvider = Provider<MansouSourceMaintenance>(
  (ref) =>
      MansouSourceMaintenance(ref.watch(mansouSourceMaintenanceClientProvider)),
);
final mansouSourceAdministrationProvider = Provider<MansouSourceAdministration>(
  (ref) => MansouSourceAdministration(
    ref.watch(mansouSourceAdministrationClientProvider),
  ),
);

final pluginTokenRepositoryProvider = Provider<MansouTokenRepository>(
  (ref) => SecurePluginTokenRepository(),
);
final pluginCatalogProvider = Provider<HttpPluginCatalog>(
  (ref) => HttpPluginCatalog(
    ref.watch(opdsHttpClientProvider),
    ref.watch(pluginTokenRepositoryProvider),
    () => ref.read(librarySourceRepositoryProvider).listSources(),
  ),
);
final pluginSourceManagerProvider = Provider<PluginSourceManager>(
  (ref) => PluginSourceManager(
    ref.watch(librarySourceRepositoryProvider),
    ref.watch(pluginTokenRepositoryProvider),
    ref.watch(publicationRepositoryProvider),
    (action) => ref.read(localDatabaseProvider).transaction(action),
  ),
);
final pluginImporterProvider = Provider<LocalPluginImporter>(
  (ref) => LocalPluginImporter(
    ref.watch(pluginCatalogProvider),
    ref.watch(localDatabaseProvider),
    ref.watch(publicationRepositoryProvider),
    ref.watch(managedAssetStoreProvider),
  ),
);

final sourceCatalogAdaptersProvider =
    Provider<Map<LibrarySourceKind, SourceCatalogAdapter>>(
      (ref) => Map.unmodifiable({
        LibrarySourceKind.plugin: ref.watch(pluginCatalogProvider),
        LibrarySourceKind.kavita: KavitaSourceCatalog(
          ref.watch(kavitaClientProvider),
        ),
        LibrarySourceKind.local: LocalLibraryCatalog(
          ref.watch(publicationRepositoryProvider),
        ),
        LibrarySourceKind.opds: HttpOpdsSourceCatalog(
          ref.watch(opdsCatalogClientProvider),
          ref.watch(opdsCredentialsRepositoryProvider),
          ref.watch(opdsHttpClientProvider),
        ),
        LibrarySourceKind.mansou: ref.watch(mansouCatalogProvider),
        LibrarySourceKind.audiobookshelf: AudiobookshelfSourceCatalog(
          ref.watch(audiobookshelfClientProvider),
        ),
      }),
    );
final sourceCatalogProvider = Provider<SourceCatalog>(
  (ref) => SourceCatalogRegistry(ref.watch(sourceCatalogAdaptersProvider)),
);

final searchScopeRepositoryProvider = Provider<SearchScopeRepository>(
  (ref) => SharedPreferencesSearchScopeRepository(),
);

final searchHistoryRepositoryProvider = Provider<SearchHistoryRepository>(
  (ref) => SharedPreferencesSearchHistoryRepository(),
);

final searchHistoryProvider =
    AsyncNotifierProvider<SearchHistoryController, List<String>>(
      SearchHistoryController.new,
    );

class SearchHistoryController extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() =>
      ref.watch(searchHistoryRepositoryProvider).load();

  Future<void> record(String query) async {
    final repository = ref.read(searchHistoryRepositoryProvider);
    await repository.record(query);
    final history = await repository.load();
    if (ref.mounted) state = AsyncData(history);
  }

  Future<void> clear() async {
    final repository = ref.read(searchHistoryRepositoryProvider);
    await repository.clear();
    final history = await repository.load();
    if (ref.mounted) state = AsyncData(history);
  }
}

final catalogLibraryProvider = Provider<CatalogLibrary>(
  (ref) => CatalogLibrary(
    ref.watch(publicationRepositoryProvider),
    catalog: ref.watch(sourceCatalogProvider),
    sources: ref.watch(librarySourceRepositoryProvider),
    transaction: (operation) =>
        ref.read(localDatabaseProvider).transaction(operation),
  ),
);

final catalogRemoteSourcesProvider =
    FutureProvider.family<List<CatalogRemoteSource>, LibrarySource>(
      (ref, source) => ref.watch(sourceCatalogProvider).sources(source),
    );

final opdsCoverBytesProvider = FutureProvider.autoDispose
    .family<Uint8List, ({LibrarySource source, Uri location})>((
      ref,
      request,
    ) async {
      final credentials = await ref
          .watch(opdsCredentialsRepositoryProvider)
          .load(request.source.id);
      final abort = Completer<void>();
      ref.onDispose(abort.complete);
      final response = await ref
          .watch(remoteAssetFetcherProvider)
          .fetch(
            request.location,
            abortTrigger: abort.future,
            credentials:
                request.location.origin == request.source.endpoint?.origin ||
                    (credentials?.url?.origins.any(
                          (item) => item.origin == request.location.origin,
                        ) ??
                        false)
                ? credentials
                : null,
          );
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.bytes) {
        bytes.add(chunk);
        if (bytes.length > 16 * 1024 * 1024) {
          throw const FormatException('OPDS cover too large');
        }
      }
      return bytes.takeBytes();
    }, retry: (_, _) => null);

final opdsCollectionCoverBytesProvider = FutureProvider.autoDispose
    .family<Uint8List, Uri>((ref, location) async {
      final scope = OpdsUrlCredentials.scopeOf(location);
      if (scope == null) {
        throw const FormatException('Ambiguous OPDS cover source');
      }
      final sources = await ref.watch(librarySourcesProvider.future);
      final matches = sources
          .where(
            (source) =>
                source.kind == LibrarySourceKind.opds &&
                source.id.endsWith(':$scope'),
          )
          .toList();
      if (matches.length != 1) {
        throw const FormatException('OPDS cover source unavailable');
      }
      return ref.watch(
        opdsCoverBytesProvider((source: matches.single, location: location))
            .future,
      );
    }, retry: (_, _) => null);

final sourceCoverHeadersProvider =
    FutureProvider.family<Map<String, String>, LibrarySource>((
      ref,
      source,
    ) async {
      if (source.kind == LibrarySourceKind.audiobookshelf) {
        final token = await ref
            .watch(audiobookshelfTokenRepositoryProvider)
            .load(source.id);
        return {
          if (token?.isNotEmpty == true) 'Authorization': 'Bearer $token',
        };
      }
      if (source.kind == LibrarySourceKind.mansou) {
        final token = await ref
            .watch(mansouTokenRepositoryProvider)
            .load(source.id);
        return {
          if (token?.isNotEmpty == true) 'Authorization': 'Bearer $token',
        };
      }
      if (source.kind == LibrarySourceKind.opds) {
        final credentials = await ref
            .watch(opdsCredentialsRepositoryProvider)
            .load(source.id);
        return {
          if (credentials?.hasBasic == true)
            'Authorization': credentials!.authorizationHeader,
        };
      }
      return {};
    });

final mansouTokenRepositoryProvider = Provider<MansouTokenRepository>((ref) {
  return SecureMansouTokenRepository();
});

final mansouSourceManagerProvider = Provider<MansouSourceManager>((ref) {
  return MansouSourceManager(
    ref.watch(librarySourceRepositoryProvider),
    ref.watch(mansouTokenRepositoryProvider),
    ref.watch(publicationRepositoryProvider),
  );
});

final mansouDownloadsProvider = FutureProvider.autoDispose
    .family<List<MansouDownload>, LibrarySource>((ref, source) async {
      final token = await ref
          .watch(mansouTokenRepositoryProvider)
          .load(source.id);
      return ref
          .watch(mansouClientProvider)
          .listDownloads(source, token: token);
    });

final mansouDownloadImporterProvider = Provider<MansouDownloadImporter>((ref) {
  return MansouDownloadImporter(
    ref.watch(publicationRepositoryProvider),
    ref.watch(mansouClientProvider),
    ref.watch(mansouTokenRepositoryProvider),
    ref.watch(managedAssetStoreProvider),
    inspector: ref.watch(publicationFormatInspectorProvider),
    covers: ref.watch(publicationCoverStoreProvider),
  );
});

final bookCollectionRepositoryProvider = Provider<BookCollectionRepository>((
  ref,
) {
  return DriftBookCollectionRepository(ref.watch(localDatabaseProvider));
});

final opdsHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final opdsCatalogClientProvider = Provider<OpdsCatalogClient>((ref) {
  return HttpOpdsCatalogClient(ref.watch(opdsHttpClientProvider));
});

final remoteAssetFetcherProvider = Provider<RemoteAssetFetcher>((ref) {
  return HttpRemoteAssetFetcher(ref.watch(opdsHttpClientProvider));
});

final managedAssetStoreProvider = Provider<ManagedAssetStore>(
  (ref) => AppSupportManagedAssetStore(),
);

final flowConversionDirectoryProvider = FutureProvider<Directory>((ref) async {
  final directory = await getApplicationSupportDirectory();
  return Directory.fromUri(directory.uri.resolve('fbooks/flow-conversions/'));
});

final flowConversionArtifactsProvider =
    FutureProvider<FlowConversionArtifactRepository>((ref) async {
      final store = LocalFlowConversionArtifacts(
        await ref.watch(flowConversionDirectoryProvider.future),
      );
      try {
        final books = await ref
            .read(publicationRepositoryProvider)
            .listPublications();
        await store.prune(
          publicationIds: books.map((book) => book.id).toSet(),
          assetIds: {
            for (final book in books)
              book.id: book.assets.map((asset) => asset.id).toSet(),
          },
          converterVersion: LocalEpubFlowConversion.chapterConverterVersion,
          profileVersion: LocalEpubFlowConversion.profileVersion,
        );
      } on FileSystemException catch (error) {
        Logger('reader.conversion')
            .warning('Cache maintenance failed: ${error.osError?.errorCode}');
      } on FormatException {
        Logger('reader.conversion')
            .warning('Cache maintenance skipped invalid entries');
      }
      return store;
    });

final epubSourceSnapshotsProvider = Provider<EpubSourceSnapshots>(
  (ref) => EpubSourceSnapshots.temporary(),
);

final flowPublicationConverterProvider =
    FutureProvider<FlowPublicationConverter>(
      (ref) async => LocalEpubFlowConversion(
        await ref.watch(flowConversionArtifactsProvider.future),
        sourceSnapshots: ref.watch(epubSourceSnapshotsProvider),
      ),
    );

final opdsCredentialsRepositoryProvider = Provider<OpdsCredentialsRepository>(
  (ref) => SecureOpdsCredentialsRepository(),
);

final opdsAcquisitionImporterProvider = Provider<OpdsAcquisitionImporter>((
  ref,
) {
  return OpdsAcquisitionImporter(
    ref.watch(publicationRepositoryProvider),
    ref.watch(remoteAssetFetcherProvider),
    ref.watch(managedAssetStoreProvider),
    credentialsRepository: ref.watch(opdsCredentialsRepositoryProvider),
  );
});

final progressProfileProvider = Provider<ProgressProfile>(
  (ref) => ProgressProfile(SecureFileCredentials('webdav-progress')),
);

final _webdavSyncClientProvider = Provider<WebdavProgress>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return WebdavProgress(client);
});

final highlightSyncProvider = Provider<HighlightSync>((ref) {
  final progress = ref.watch(epubProgressSyncProvider);
  return HighlightSync(
    progress,
    WebdavHighlightStore(ref.watch(localDatabaseProvider), progress.store),
    ref.watch(_webdavSyncClientProvider),
    ref.watch(annotationAnchorProofCodecProvider),
  );
});

final bookmarkSyncProvider = Provider<BookmarkSync>((ref) {
  final progress = ref.watch(epubProgressSyncProvider);
  return BookmarkSync(
    progress,
    WebdavBookmarkStore(ref.watch(localDatabaseProvider), progress.store),
    ref.watch(_webdavSyncClientProvider),
  );
});

final epubProgressSyncProvider = Provider<EpubProgressSync>((ref) {
  return EpubProgressSync(
    EpubProgressStore(
      ref.watch(localDatabaseProvider),
      ref.watch(publicationVersionSessionsProvider).hasReaders,
    ),
    ref.watch(_webdavSyncClientProvider),
    ref.watch(flowReadingSessionFactoryProvider),
    loadPages: LocalProgressPages(
      ArchiveComicReaderSessionFactory(
        ref.watch(comicArchiveFileNameEncodingRepositoryProvider),
      ),
    ).load,
  );
});

final kavitaProgressSyncProvider = Provider<KavitaProgressSync>((ref) {
  final client = ref.watch(kavitaClientProvider);
  return KavitaProgressSync(
    DriftKavitaSyncStore(
      ref.watch(localDatabaseProvider),
      hasReaders: ref.watch(publicationVersionSessionsProvider).hasReaders,
    ),
    VerifiedKavitaProgressTargetResolver(
      client,
      ArchiveComicReaderSessionFactory(
        ref.watch(comicArchiveFileNameEncodingRepositoryProvider),
      ),
      ref.watch(kavitaTokenRepositoryProvider),
    ),
    client as KavitaProgressClient,
  );
});

final readingProgressRepositoryProvider = Provider<ReadingProgressRepository>(
  (ref) => DriftReadingProgressRepository(ref.watch(localDatabaseProvider)),
);

final publicationVersionRepositoryProvider =
    Provider<PublicationVersionRepository>(
      (ref) =>
          DriftPublicationVersionRepository(ref.watch(localDatabaseProvider)),
    );
final publicationVersionSessionsProvider = Provider<PublicationVersionSessions>(
  (ref) => PublicationVersionSessions(
    beforeSuspend: (id) async {
      final speech = ref.read(speechPlaybackProvider).asData?.value;
      if (speech?.checkpoint.queue.any((item) => item.publicationId == id) ==
          true) {
        final controller = ref.read(speechControllerProvider);
        await controller.stop();
        if (controller.state.error != null) {
          throw StateError('Unable to save speech before version switch');
        }
      }
      final overlay = ref.read(mediaOverlayPlaybackProvider).asData?.value;
      if (overlay?.publicationId == id) {
        final controller = ref.read(mediaOverlayControllerProvider);
        await controller.stop();
        if (controller.state.error != null) {
          throw StateError('Unable to stop narration before version switch');
        }
      }
    },
  ),
);
final publicationVersionsProvider = Provider<PublicationVersions>(
  (ref) => PublicationVersions(
    repository: ref.watch(publicationVersionRepositoryProvider),
    publications: ref.watch(publicationRepositoryProvider),
    files: LocalPublicationVersionFiles(
      inspector: ref.watch(publicationFormatInspectorProvider),
    ),
    sessions: ref.watch(publicationVersionSessionsProvider),
    readStructure: PublicationVersionStructure(
      ref.watch(flowReadingSessionFactoryProvider),
    ).read,
    discardDuplicateManagedFile: ref.watch(managedAssetStoreProvider).delete,
  ),
);

final annotationDifferenceSourceFactoryProvider =
    Provider<AnnotationDifferenceSourceFactory>(
      (ref) => LocalAnnotationDifferenceSources(
        ref.watch(flowReadingSessionFactoryProvider),
      ).open,
    );

final annotationDifferenceMigrationProvider =
    Provider<AnnotationDifferenceMigration>(
      (ref) => AnnotationDifferenceMigration(
        versions: ref.watch(publicationVersionRepositoryProvider),
        publications: ref.watch(publicationRepositoryProvider),
        annotations: ref.watch(readingAnnotationRepositoryProvider),
        files: ref.watch(publicationVersionsProvider).files,
        openSource: ref.watch(annotationDifferenceSourceFactoryProvider),
        codec: ref.watch(annotationAnchorProofCodecProvider),
        bindingLookup: ref.watch(annotationVersionBindingLookupProvider),
      ),
    );

final comicReadingPreferencesRepositoryProvider =
    Provider<ComicReadingPreferencesRepository>(
      (ref) => SharedPreferencesComicReadingPreferencesRepository(),
    );

final readerDisplayPreferencesRepositoryProvider =
    Provider<ReaderDisplayPreferencesRepository>(
      (ref) => SharedPreferencesReaderDisplayPreferencesRepository(),
    );

final readerDisplayPreferencesProvider =
    AsyncNotifierProvider<
      ReaderDisplayPreferencesController,
      ReaderDisplayPreferences
    >(ReaderDisplayPreferencesController.new);

class ReaderDisplayPreferencesController
    extends AsyncNotifier<ReaderDisplayPreferences> {
  Future<void> _writes = Future.value();

  @override
  Future<ReaderDisplayPreferences> build() =>
      ref.watch(readerDisplayPreferencesRepositoryProvider).load();

  Future<void> save(
    ReaderDisplayPreferences Function(ReaderDisplayPreferences) change,
  ) {
    final repository = ref.read(readerDisplayPreferencesRepositoryProvider);
    // 两个设置可快速交错操作，后一次修改必须基于前一次成功保存的值。
    _writes = _writes.catchError((Object _) {}).then((_) async {
      final preferences = change(await future);
      await repository.save(preferences);
      if (ref.mounted) state = AsyncData(preferences);
    });
    return _writes;
  }
}

final appSettingsRepositoryProvider = Provider<AppSettingsRepository>((ref) {
  return SharedPreferencesAppSettingsRepository();
});

final comicArchiveFileNameEncodingRepositoryProvider =
    Provider<ComicArchiveFileNameEncodingRepository>((ref) {
      return SharedPreferencesComicArchiveFileNameEncodingRepository();
    });

final audioMetadataRefreshProvider = Provider<AudioMetadataRefresh>(
  (ref) => AudioMetadataRefresh(
    publications: ref.watch(publicationRepositoryProvider),
    reader: ref.watch(audioMetadataReaderProvider),
    tracks: ref.watch(audioTrackRepositoryProvider),
    covers: ref.watch(publicationCoverStoreProvider),
    files: ref.watch(managedAssetStoreProvider),
    transaction: (action) =>
        ref.read(localDatabaseProvider).transaction(action),
  ),
);
final audioMetadataReaderProvider = Provider<AudioMetadataReader>(
  (ref) => const EmbeddedAudioMetadataReader(),
);
final audioPublicationImporterProvider = Provider<AudioPublicationImporter>(
  (ref) => AudioPublicationImporter(
    publications: ref.watch(publicationRepositoryProvider),
    tracks: ref.watch(audioTrackRepositoryProvider),
    inspector: ref.watch(audioFileInspectorProvider),
    transaction: (action) =>
        ref.read(localDatabaseProvider).transaction(action),
  ),
);

final publicationFormatInspectorProvider = Provider<PublicationFormatInspector>(
  (ref) => PublicationInspectorRegistry([
    ArchiveComicPublicationInspector(),
    EpubPublicationInspector(),
    MobiPublicationInspector(),
    Fb2PublicationInspector(),
    LocalDocumentPublicationInspector(),
    PdfPublicationInspector(),
    TextPublicationInspector(),
    AudioPublicationInspector(
      ref.watch(audioFileInspectorProvider),
      metadataReader: ref.watch(audioMetadataReaderProvider),
    ),
  ]),
);

final publicationCoverStoreProvider = Provider<PublicationCoverStore>(
  (ref) => PublicationCoverStore(ref.watch(managedAssetStoreProvider)),
);

final localSvgImageProvider = FutureProvider.autoDispose
    .family<PreparedSvgImage, Uri>(
      (ref, location) => readLocalSvgImage(location),
    );

final textReadingPreferencesRepositoryProvider =
    Provider<TextReadingPreferencesRepository>((ref) {
      return SharedPreferencesTextReadingPreferencesRepository();
    });

final localPublicationPickerProvider = Provider<LocalPublicationPicker>((ref) {
  return FilePickerLocalPublicationPicker();
});

final localImageFolderPickerProvider = Provider<LocalImageFolderPicker>(
  (ref) => ImageFolderPicker(),
);

final localDocumentFolderPickerProvider = Provider<LocalDocumentFolderPicker>(
  (ref) => Platform.isIOS
      ? IosDocumentFolderPicker()
      : Platform.isAndroid
      ? AndroidDocumentFolderPicker()
      : FilePickerDocumentFolderPicker(),
);
final localPublicationAssetWriterProvider =
    Provider<LocalPublicationAssetWriter>(
      (ref) => LocalDocumentAssetWriter(ref.watch(managedAssetStoreProvider)),
    );

final localPublicationImporterProvider = Provider<LocalPublicationImporter>((
  ref,
) {
  return LocalPublicationImporter(
    ref.watch(publicationRepositoryProvider),
    ref.watch(managedAssetStoreProvider),
    publicationFormatInspector: ref.watch(publicationFormatInspectorProvider),
    publicationCoverStore: ref.watch(publicationCoverStoreProvider),
    assetWriter: ref.watch(localPublicationAssetWriterProvider),
    audioImporter: () => ref.read(audioPublicationImporterProvider),
  );
});

final libraryPublicationRemoverProvider = Provider<LibraryPublicationRemover>(
  (ref) => LibraryPublicationRemover(
    ref.watch(publicationRepositoryProvider),
    ref.watch(managedAssetStoreProvider),
    ref.watch(comicArchiveFileNameEncodingRepositoryProvider),
    versions: ref.watch(publicationVersionRepositoryProvider),
    versionSessions: ref.watch(publicationVersionSessionsProvider),
  ),
);

final libraryNavigationControllerProvider =
    NotifierProvider<LibraryNavigationController, int>(
      LibraryNavigationController.new,
    );

final systemFileOpenSourceProvider = Provider<SystemFileOpenSource>(
  (ref) => const EmptySystemFileOpenSource(),
);
final wifiTransferProvider = Provider<WifiTransfer>((ref) {
  final transfer = LocalWifiTransfer(
    tasks: ref.watch(transferTasksProvider),
    availableBytes: ref.watch(availableStorageBytesProvider),
  );
  ref.onDispose(() => unawaited(transfer.close()));
  return transfer;
});
final wifiTransferStateProvider = StreamProvider<WifiTransferState>((
  ref,
) async* {
  final transfer = ref.watch(wifiTransferProvider);
  yield transfer.state;
  yield* transfer.states;
});
final pendingFileOpenSourceProvider = Provider<SystemFileOpenSource>((ref) {
  final source = CompositeSystemFileOpenSource({
    'system': ref.watch(systemFileOpenSourceProvider),
  });
  ref.onDispose(() => unawaited(source.close()));
  return source;
});
final publicationImportCoordinatorProvider = Provider(
  (ref) => PublicationImportCoordinator(),
);
final openSystemPublicationsProvider = Provider(
  (ref) => OpenSystemPublications(
    ref.watch(localPublicationDropImporterProvider),
    ref.watch(publicationRepositoryProvider),
    sharedIdentity: const FileSharedPublicationIdentity(),
  ),
);

final publicationUrlImporterProvider = Provider<PublicationUrlImporter>(
  (ref) => HttpPublicationUrlImporter(
    opener: ref.watch(openSystemPublicationsProvider),
    repository: ref.watch(publicationRepositoryProvider),
    repairer: ref.watch(localPublicationRepairerProvider),
    documentImporter: ref.watch(localPublicationImporterProvider),
  ),
);

final localPublicationDropImporterProvider =
    Provider<LocalPublicationDropImporter>(
      (ref) => DesktopPublicationDropImporter(
        ref.watch(localPublicationImporterProvider),
        ref.watch(localDocumentFolderPickerProvider),
      ),
    );

final localPublicationRepairerProvider = Provider<LocalPublicationRepairer>(
  (ref) => LocalPublicationRepairer(
    ref.watch(publicationRepositoryProvider),
    ref.watch(managedAssetStoreProvider),
    versions: ref.watch(publicationVersionsProvider),
    sharedIdentity: const FileSharedPublicationIdentity(),
    comicArchiveFileNameEncodingRepository: ref.watch(
      comicArchiveFileNameEncodingRepositoryProvider,
    ),
    publicationFormatInspector: ref.watch(publicationFormatInspectorProvider),
    publicationCoverStore: ref.watch(publicationCoverStoreProvider),
    assetWriter: ref.watch(localPublicationAssetWriterProvider),
  ),
);

final comicReaderSessionFactoryProvider = Provider<ComicReaderSessionFactory>(
  (ref) => KavitaComicSessionFactory(
    SourceComicSessionFactory(
      ArchiveComicReaderSessionFactory(
        ref.watch(comicArchiveFileNameEncodingRepositoryProvider),
      ),
      ref.watch(sourceCatalogProvider),
      ref.watch(mansouCatalogProvider),
      ref.watch(readingProgressRepositoryProvider),
    ),
    ref.watch(kavitaClientProvider),
  ),
);

final flowReadingSessionFactoryProvider = Provider<FlowReadingSessionFactory>(
  (ref) => SourceFlowSessionFactory(
    ConvertingFlowReadingSessionFactory(
      legacy: LocalFlowReadingSessionFactory(
        sourceSnapshots: ref.watch(epubSourceSnapshotsProvider),
      ),
      converter: () => ref.read(flowPublicationConverterProvider.future),
      loadRecords: (id) async {
        final progress = ref.read(readingProgressRepositoryProvider);
        final bookmarks = ref.read(readingBookmarkRepositoryProvider);
        final annotations = ref.read(readingAnnotationRepositoryProvider);
        final speech = ref.read(speechPlaybackRepositoryProvider);
        return FlowReadingCompatibilityRecords(
          progress: await progress.load(id),
          bookmarks: await bookmarks.list(id),
          annotations: await annotations.list(id),
          speechLocators: [
            for (final item in (await speech.load()).queue)
              if (item.publicationId == id) item.locator,
          ],
        );
      },
    ),
    ref.watch(sourceCatalogProvider),
  ),
);

final libraryPublicationsProvider = StreamProvider<List<Publication>>((ref) {
  return ref.watch(publicationRepositoryProvider).watchPublications();
});

final bookCollectionsProvider = StreamProvider<List<BookCollection>>((ref) {
  return ref.watch(bookCollectionRepositoryProvider).watchCollections();
});

final collectionPublicationIdsProvider =
    StreamProvider.family<List<PublicationId>, String>((ref, collectionId) {
      return ref
          .watch(bookCollectionRepositoryProvider)
          .watchPublicationIds(collectionId);
    });

final comicReaderSessionProvider = FutureProvider.autoDispose
    .family<ComicReaderSession, PublicationId>((ref, publicationId) async {
      final cancellation = MansouImportCancellation();
      ref.onDispose(() => cancellation.isCancelled = true);
      final publication = await ref
          .watch(publicationRepositoryProvider)
          .findById(publicationId);
      if (publication == null) {
        throw StateError('Publication $publicationId was not found');
      }
      cancellation.check();
      final direct = RemoteComicReader.identity(publication);
      if (direct != null) {
        final kind = LibrarySourceKind.values
            .where((k) => k.isFileSource && k.name == direct.host)
            .firstOrNull;
        if (kind == null) throw RemoteFileFailure.invalidFile;
        final session = await ref
            .watch(remoteComicReaderProvider(kind))
            .open(publication, cancellation);
        cancellation.check();
        ref.onDispose(() => unawaited(session.close()));
        return session;
      }
      final factory = ref.watch(comicReaderSessionFactoryProvider);
      final session = await (factory is CancellableComicReaderSessionFactory
          ? factory.open(publication, cancellation: cancellation)
          : factory.open(publication));
      if (cancellation.isCancelled) {
        await session.close();
        throw const MansouImportCancelled();
      }
      ref.onDispose(() => unawaited(session.close()));
      return session;
    });

final readingProgressProvider =
    FutureProvider.family<ReadingProgress?, PublicationId>((
      ref,
      publicationId,
    ) {
      return ref.watch(readingProgressRepositoryProvider).load(publicationId);
    });

final comicReadingPreferencesProvider = FutureProvider<ComicReadingPreferences>(
  (ref) {
    return ref.watch(comicReadingPreferencesRepositoryProvider).load();
  },
);

final appSettingsProvider = FutureProvider<AppSettings>((ref) {
  return ref.watch(appSettingsRepositoryProvider).load();
});

final textReadingPreferencesProvider = FutureProvider<TextReadingPreferences>(
  (ref) => ref.watch(textReadingPreferencesRepositoryProvider).load(),
);

final flowReadingSessionProvider = FutureProvider.autoDispose
    .family<FlowReadingSession, PublicationId>((ref, publicationId) async {
      final cancellation = MansouImportCancellation();
      ref.onDispose(() => cancellation.isCancelled = true);
      final publication = await ref
          .watch(publicationRepositoryProvider)
          .findById(publicationId);
      if (publication == null) {
        throw StateError('Publication $publicationId was not found');
      }
      cancellation.check();
      final factory = ref.watch(flowReadingSessionFactoryProvider);
      final session = await (factory is SourceFlowSessionFactory
          ? factory.open(publication, cancellation: cancellation)
          : factory.open(publication));
      if (cancellation.isCancelled) {
        await session.close();
        throw const MansouImportCancelled();
      }
      ref.onDispose(() => unawaited(session.close()));
      return session;
    }, retry: _flowSessionRetry);

Duration? _flowSessionRetry(int count, Object error) =>
    error is EpubNavigationException
        ? null
        : ProviderContainer.defaultRetry(count, error);

/// Loads an exact page count for fixed-layout publications, or the chapter
/// count for reflowable publications whose page count changes with appearance.
final publicationContentInfoProvider =
    FutureProvider.family<PublicationContentInfo?, PublicationId>((
      ref,
      publicationId,
    ) async {
      final publication = await ref
          .watch(publicationRepositoryProvider)
          .findById(publicationId);
      if (publication == null) {
        return null;
      }
      return switch (publication.format) {
        PublicationFormat.comicArchive => _comicContentInfo(ref, publication),
        PublicationFormat.epub ||
        PublicationFormat.mobi ||
        PublicationFormat.fb2 ||
        PublicationFormat.markdown ||
        PublicationFormat.html ||
        PublicationFormat.text => _flowContentInfo(ref, publication),
        PublicationFormat.pdf => _pdfContentInfo(publication),
        PublicationFormat.comicDirectory || PublicationFormat.audio => null,
      };
    });

Future<PublicationContentInfo> _comicContentInfo(
  Ref ref,
  Publication publication,
) async {
  final session = await ref
      .watch(comicReaderSessionFactoryProvider)
      .open(publication);
  try {
    return session.document.chapters.isEmpty
        ? PublicationContentInfo.pages(session.document.pages.length)
        : PublicationContentInfo.chapters(session.document.chapters.length);
  } finally {
    await session.close();
  }
}

Future<PublicationContentInfo> _flowContentInfo(
  Ref ref,
  Publication publication,
) async {
  final session = await ref
      .watch(flowReadingSessionFactoryProvider)
      .open(publication);
  try {
    return PublicationContentInfo.chapters(session.document.chapters.length);
  } finally {
    await session.close();
  }
}

Future<PublicationContentInfo?> _pdfContentInfo(Publication publication) async {
  final asset = publication.assets
      .where((asset) => asset.kind.isReadableLocalFile)
      .firstOrNull;
  if (asset == null ||
      asset.location.scheme != 'file' ||
      !await File.fromUri(asset.location).exists()) {
    return null;
  }
  await pdfrxFlutterInitialize();
  final document = await PdfDocument.openFile(asset.location.toFilePath());
  try {
    return PublicationContentInfo.pages(document.pages.length);
  } finally {
    await document.dispose();
  }
}

final opdsCatalogProvider =
    FutureProvider.family<OpdsCatalog, OpdsCatalogRequest>((
      ref,
      request,
    ) async {
      final credentials = await ref
          .watch(opdsCredentialsRepositoryProvider)
          .load(request.sourceId);
      return ref
          .watch(opdsCatalogClientProvider)
          .fetch(request.endpoint, credentials: credentials);
    });

final pdfReadingPreferencesRepositoryProvider =
    Provider<PdfReadingPreferencesRepository>(
      (ref) => SharedPreferencesPdfReadingPreferencesRepository(),
    );

final pdfReadingPreferencesProvider = FutureProvider<PdfReadingPreferences>(
  (ref) => ref.watch(pdfReadingPreferencesRepositoryProvider).load(),
);

final bookTextSearchProvider = Provider<BookTextSearch>(
  (ref) => const BookTextSearch(),
);

final pdfBookSearchSourceProvider = Provider.autoDispose
    .family<BookSearchSource, PdfDocument>(
      (ref, document) => PdfBookSearchSource(document),
    );

final readingBookmarkRepositoryProvider = Provider<ReadingBookmarkRepository>(
  (ref) => DriftReadingBookmarkRepository(ref.watch(localDatabaseProvider)),
);

final readingBookmarksProvider = FutureProvider.autoDispose
    .family<List<ReadingBookmark>, PublicationId>(
      (ref, id) => ref.watch(readingBookmarkRepositoryProvider).list(id),
    );

final readingAnnotationRepositoryProvider =
    Provider<ReadingAnnotationRepository>(
      (ref) =>
          DriftReadingAnnotationRepository(ref.watch(localDatabaseProvider)),
    );
final readingAnnotationsProvider = FutureProvider.autoDispose
    .family<List<ReadingAnnotation>, PublicationId>(
      (ref, id) => ref.watch(readingAnnotationRepositoryProvider).list(id),
    );

final annotationAnchorProofCodecProvider = Provider<AnnotationAnchorProofCodec>(
  (ref) => const JsonAnnotationAnchorProofCodec(),
);

final pdfReadingSourceFactoryProvider = Provider<PdfReadingSourceFactory>(
  (ref) => PdfReadingSource.open,
);

final flowAnnotationResolverProvider = Provider.autoDispose
    .family<AnnotationResolver, FlowReadingSession>(
      (ref, session) => AnnotationResolver(
        reader: FlowAnnotationEvidenceReader(session),
        codec: ref.watch(annotationAnchorProofCodecProvider),
        bindingLookup: ref.watch(annotationVersionBindingLookupProvider),
      ),
    );

final annotationVersionBindingLookupProvider =
    Provider<
      Future<({ReadingAnnotation annotation, String bindingId})?> Function(
        ReadingAnnotation,
        AnnotationSourceIdentity,
      )
    >((ref) {
      return (original, source) async {
        if (source.scope != 'original-file') return null;
        final repository = ref.read(publicationVersionRepositoryProvider);
        final versions = await repository.list(original.publicationId);
        if (versions.isEmpty) return null;
        final matching = versions
            .where((v) => v.sha256 == source.sha256)
            .firstOrNull;
        if (matching == null) return null;
        final binding =
            activeAnnotationBindings(
                  await repository.bindings(original.publicationId),
                )
                .where(
                  (b) =>
                      b.annotationId == original.id &&
                      b.versionId == matching.id &&
                      bindingPreservesOriginal(b, original),
                )
                .firstOrNull;
        return binding == null
            ? null
            : (annotation: binding.project(original), bindingId: binding.id);
      };
    });

final flowAnnotationResolutionsProvider = FutureProvider.autoDispose
    .family<Map<String, AnnotationResolution>, FlowReadingSession>((
      ref,
      session,
    ) async {
      var cancelled = false;
      ref.onDispose(() => cancelled = true);
      final annotations = await ref.watch(
        readingAnnotationsProvider(session.document.publicationId).future,
      );
      if (annotations.isEmpty) return const {};
      final resolver = ref.watch(flowAnnotationResolverProvider(session));
      final result = <String, AnnotationResolution>{};
      for (final annotation in annotations) {
        result[annotation.id] = await resolver.resolve(
          annotation,
          isCancelled: () => cancelled,
        );
      }
      return Map.unmodifiable(result);
    });

// 两套渲染引擎只展示当前会话已核实的持久批注。
final flowConfirmedHighlightsProvider = Provider.autoDispose
    .family<List<ResolvedReadingHighlight>, FlowReadingSession>((ref, session) {
      final annotations = ref
          .watch(readingAnnotationsProvider(session.document.publicationId))
          .asData
          ?.value;
      if (annotations == null || annotations.isEmpty) return const [];
      final resolutions = ref
          .watch(flowAnnotationResolutionsProvider(session))
          .asData
          ?.value;
      if (resolutions == null) return const [];
      return [
        for (final annotation in annotations)
          if (resolutions[annotation.id]?.isValid == true)
            ResolvedReadingHighlight(annotation, resolutions[annotation.id]!),
      ];
    });

final epubCfiAvailableProvider = FutureProvider.autoDispose
    .family<bool, PublicationId>(
      (ref, id) async =>
          (await ref.watch(publicationRepositoryProvider).findById(id))
              ?.format ==
          PublicationFormat.epub,
    );

final prepareEpubMediaProvider = Provider((ref) => EpubMediaController.prepare);

final openEpubOriginalProvider = Provider<OpenEpubOriginal>((ref) {
  final publications = ref.watch(publicationRepositoryProvider);
  final snapshots = ref.watch(epubSourceSnapshotsProvider);
  return (session, chapter, cancelled) async {
    final book = await publications.findById(session.document.publicationId);
    if (book == null) throw const FormatException('Missing EPUB');
    if (book.format == PublicationFormat.mobi && session is Kf8PreviewSession &&
        session.canPreviewKf8 && book.id == session.document.publicationId) {
      return session.openKf8(chapter, cancelled);
    }
    return LocalEpubOriginal.open(snapshots, book, session, chapter, cancelled);
  };
});

// 同章可见控件复用已核验的原件快照和解析进程，最后一个离屏时关闭。
final epubMediaChapterProvider = FutureProvider.autoDispose
    .family<EpubChapterMedia, (FlowReadingSession, int)>((ref, key) async {
      final session = key.$1;
      if (session is FlowChapterMediaSession) {
        return (session as FlowChapterMediaSession).openChapterMedia(key.$2);
      }
      final open = ref.watch(openEpubOriginalProvider);
      final source = await open(key.$1, key.$2, () => !ref.mounted);
      if (!ref.mounted) {
        await source.close();
        throw StateError('Reader closed');
      }
      ref.onDispose(() => unawaited(source.close()));
      await source.read(source.location);
      return source as EpubChapterMedia;
    }, retry: (_, _) => null);

final epubCfiMappingFactoryProvider = Provider<EpubCfiMappingFactory>(
  (ref) =>
      LocalEpubCfiMapping(snapshots: ref.watch(epubSourceSnapshotsProvider))
          .open,
);

final annotationExportWriterProvider = Provider<AnnotationExportWriter>(
  (ref) => FilePickerAnnotationExportWriter(
    cfiSupplement: AnnotationCfiExport(
      sessions: ref.watch(flowReadingSessionFactoryProvider),
      mappings: ref.watch(epubCfiMappingFactoryProvider),
      codec: ref.watch(annotationAnchorProofCodecProvider),
    ).call,
  ),
);
final exportReadingAnnotationsProvider = Provider<ExportReadingAnnotations>(
  (ref) => ExportReadingAnnotations(
    publications: ref.watch(publicationRepositoryProvider),
    annotations: ref.watch(readingAnnotationRepositoryProvider),
    writer: ref.watch(annotationExportWriterProvider),
  ),
);

final readerFontRepositoryProvider = Provider<ReaderFontRepository>(
  (ref) => LocalReaderFontRepository(),
);

final readerFontsProvider = FutureProvider<List<ReaderFont>>(
  (ref) => ref.watch(readerFontRepositoryProvider).load(),
);

final textReadingOverrideRepositoryProvider =
    Provider<TextReadingOverrideRepository>(
      (ref) => SharedPreferencesTextReadingOverrideRepository(),
    );

final textReadingOverrideProvider =
    FutureProvider.family<TextReadingPreferences?, PublicationId>(
      (ref, id) => ref.watch(textReadingOverrideRepositoryProvider).load(id),
    );

final effectiveTextReadingPreferencesProvider =
    FutureProvider.family<TextReadingPreferences, PublicationId>((
      ref,
      id,
    ) async {
      final global = ref.watch(textReadingPreferencesProvider.future);
      final book = ref.watch(textReadingOverrideProvider(id).future);
      final values = await Future.wait<TextReadingPreferences?>([global, book]);
      return values[1] ?? values[0]!;
    });

final libraryBackupProvider = Provider<LibraryBackup>(
  (ref) => LocalLibraryBackup(ref.watch(localDatabaseProvider)),
);
final remoteBackupProvider = Provider<RemoteBackup>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  final sources = ref.watch(librarySourceRepositoryProvider);
  final profile = ref.watch(progressProfileProvider);
  return RemoteBackup(
    ref.watch(libraryBackupProvider),
    WebdavBackup(client),
    () async {
      final progress = await profile.load();
      return [
        if (progress != null) progress.root,
        for (final source in await sources.listSources())
          if (source.kind == LibrarySourceKind.webdav &&
              source.endpoint != null)
            source.endpoint!,
      ];
    },
  );
});

final backupFileExchangeProvider = Provider<BackupFileExchange>(
  (ref) => PlatformBackupFileExchange(),
);
final pendingBackupRestoresProvider = StreamProvider<int>(
  (ref) => ref
      .watch(localDatabaseProvider)
      .select(ref.watch(localDatabaseProvider).storedBackupRestores)
      .watch()
      .map((rows) => rows.length),
);

final readerHardwareKeysProvider = Provider<ReaderHardwareKeys>((ref) {
  final input = PlatformReaderHardwareKeys();
  ref.onDispose(() => unawaited(input.dispose()));
  return input;
});

final readerAssistanceRepositoryProvider =
    Provider<ReaderAssistancePreferencesRepository>(
      (ref) => SharedPreferencesReaderAssistanceRepository(),
    );
final readerAssistancePreferencesProvider =
    FutureProvider<ReaderAssistancePreferences>(
      (ref) => ref.watch(readerAssistanceRepositoryProvider).load(),
    );

final readingStatisticsRepositoryProvider =
    Provider<ReadingStatisticsRepository>(
      (ref) =>
          DriftReadingStatisticsRepository(ref.watch(localDatabaseProvider)),
    );
final readingStatisticsPreferencesRepositoryProvider =
    Provider<ReadingStatisticsPreferencesRepository>(
      (ref) => SharedPreferencesReadingStatisticsRepository(),
    );
final readingStatisticsPreferencesProvider =
    FutureProvider<ReadingStatisticsPreferences>(
      (ref) => ref.watch(readingStatisticsPreferencesRepositoryProvider).load(),
    );
final readingStatisticsCoordinatorProvider =
    Provider<ReadingStatisticsCoordinator>(
      (ref) => ReadingStatisticsCoordinator(),
    );
final readingSessionsProvider =
    StreamProvider.autoDispose<List<ReadingSessionRecord>>(
      (ref) => ref.watch(readingStatisticsRepositoryProvider).watchSessions(),
    );

final readingStatisticsWriterProvider = Provider<ReadingStatisticsWriter>((
  ref,
) {
  final writer = ReadingStatisticsWriter(
    ref.watch(readingStatisticsRepositoryProvider),
  );
  ref.onDispose(writer.close);
  return writer;
});

final readingStatisticsClockProvider = Provider<ReadingStatisticsClock>(
  (ref) => MonotonicReadingStatisticsClock(),
);

final readingStatisticsWriteErrorsProvider = StreamProvider.autoDispose<bool>(
  (ref) => ref.watch(readingStatisticsWriterProvider).watchFailures(),
);

final comicReadingOverrideRepositoryProvider =
    Provider<ReadingPreferenceOverrideRepository<ComicReadingPreferences>>(
      (ref) => SharedPreferencesPageReadingOverrideRepository(
        prefix: 'comic-book-preferences.',
        decode: decodeComicBookPreferences,
        encode: encodeComicBookPreferences,
      ),
    );
final pdfReadingOverrideRepositoryProvider =
    Provider<ReadingPreferenceOverrideRepository<PdfReadingPreferences>>(
      (ref) => SharedPreferencesPageReadingOverrideRepository(
        prefix: 'pdf-book-preferences.',
        decode: decodePdfBookPreferences,
        encode: encodePdfBookPreferences,
      ),
    );
final comicReadingOverrideProvider =
    FutureProvider.family<ComicReadingPreferences?, String>(
      (ref, id) => ref.watch(comicReadingOverrideRepositoryProvider).load(id),
    );
final pdfReadingOverrideProvider =
    FutureProvider.family<PdfReadingPreferences?, String>(
      (ref, id) => ref.watch(pdfReadingOverrideRepositoryProvider).load(id),
    );
final effectiveComicReadingPreferencesProvider =
    FutureProvider.family<ComicReadingPreferences, String>((ref, id) async {
      final global = ref.watch(comicReadingPreferencesProvider.future);
      final book = ref.watch(comicReadingOverrideProvider(id).future);
      final values = await Future.wait<ComicReadingPreferences?>([
        global,
        book,
      ]);
      return values[1] ?? values[0]!;
    });
final effectivePdfReadingPreferencesProvider =
    FutureProvider.family<PdfReadingPreferences, String>((ref, id) async {
      final global = ref.watch(pdfReadingPreferencesProvider.future);
      final book = ref.watch(pdfReadingOverrideProvider(id).future);
      final values = await Future.wait<PdfReadingPreferences?>([global, book]);
      return values[1] ?? values[0]!;
    });
final edgeSpeechEngineProvider = Provider<SpeechEngine>((ref) {
  final engine = FlowSpeechEngine(createEngine: () async => EdgeTtsEngine());
  ref.onDispose(() => unawaited(engine.close()));
  return engine;
});
final _mimoKeysProvider = Provider((ref) => SecureMimoApiKeyStore());
final mimoApiKeyStoreProvider = Provider<MimoApiKeyStore>(
  (ref) => ref.watch(_mimoKeysProvider),
);
final mimoSpeechEngineProvider = Provider<SpeechEngine>((ref) {
  final engine = FlowSpeechEngine(
    createEngine: ref.watch(_mimoKeysProvider).createEngine,
    releaseOnStop: true,
  );
  ref.onDispose(() => unawaited(engine.close()));
  return engine;
});
final speechEngineProvider = Provider<SpeechEngine>(
  (ref) => SystemSpeechEngine(),
);
final speechPlaybackRepositoryProvider = Provider<SpeechPlaybackRepository>(
  (ref) => SharedPreferencesSpeechRepository(),
);
final Provider<SystemSpeechMedia> sharedPlaybackMediaProvider =
    Provider<SystemSpeechMedia>((ref) {
      final media = SystemSpeechMedia();
      ref.onDispose(() => unawaited(media.close()));
      return media;
    });
final speechMediaProvider = Provider<SpeechMedia>(
  (ref) => ref.watch(sharedPlaybackMediaProvider),
);
final audioMediaProvider = Provider<AudioMedia>(
  (ref) => ref.watch(sharedPlaybackMediaProvider),
);
final audioTrackRepositoryProvider = Provider<AudioTrackRepository>(
  (ref) => DriftAudioTrackRepository(ref.watch(localDatabaseProvider)),
);
final audioFileInspectorProvider = Provider<AudioFileInspector>(
  (ref) => JustAudioFileInspector(),
);
final audioChapterReaderProvider = Provider<AudioChapterReader>(
  (ref) => Mp4AudioChapterReader(),
);
final audioChaptersProvider = FutureProvider.autoDispose
    .family<List<AudioChapter>, ({Uri file, String revision})>(
      (ref, key) => ref.watch(audioChapterReaderProvider).read(key.file),
    );
final audioPickerProvider = Provider<LocalAudioPicker>(
  (ref) => FilePickerAudioPicker(),
);
final audioSelectionRepositoryProvider = Provider<AudioSelectionRepository>(
  (ref) => SharedPreferencesAudioSelection(),
);
final audioEngineProvider = Provider<AudioEngine>((ref) => JustAudioEngine());
final audioOrganizationRepositoryProvider =
    Provider<AudioOrganizationRepository>(
      (ref) =>
          DriftAudioOrganizationRepository(ref.watch(localDatabaseProvider)),
    );
final audioBookBatchImporterProvider = Provider<AudioBookBatchImporter>(
  (ref) => AudioBookBatchImporter(
    publications: ref.watch(publicationRepositoryProvider),
    tracks: ref.watch(audioTrackRepositoryProvider),
    importer: ref.watch(localAudioImporterProvider),
    metadata: ref.watch(audioMetadataReaderProvider),
    covers: ref.watch(publicationCoverStoreProvider),
    prepareTarget: (id) async {
      await ref.read(audioPublicationTracksProvider).prepare(id);
    },
    transaction: (action) =>
        ref.read(localDatabaseProvider).transaction(action),
  ),
);
final localAudioImporterProvider = Provider<LocalAudioImporter>(
  (ref) => LocalAudioImporter(
    tracks: ref.watch(audioTrackRepositoryProvider),
    files: ref.watch(managedAssetStoreProvider),
    inspector: ref.watch(audioFileInspectorProvider),
    metadataReader: ref.watch(audioMetadataReaderProvider),
  ),
);
final audioPublicationTracksProvider = Provider<AudioPublicationTracks>(
  (ref) => AudioPublicationTracks(
    publications: ref.watch(publicationRepositoryProvider),
    tracks: ref.watch(audioTrackRepositoryProvider),
    inspector: ref.watch(audioFileInspectorProvider),
    refreshMetadata: ref.watch(audioMetadataRefreshProvider).refresh,
  ),
);
final audioTracksProvider = StreamProvider.autoDispose
    .family<List<AudioTrack>, String>(
      (ref, id) => ref.watch(audioTrackRepositoryProvider).watch(id),
    );
final audioControllerProvider = Provider<AudioController>((ref) {
  final controller = AudioController(
    engine: ref.watch(audioEngineProvider),
    tracks: ref.watch(audioTrackRepositoryProvider),
    selection: ref.watch(audioSelectionRepositoryProvider),
    inspector: ref.watch(audioFileInspectorProvider),
    publications: ref.watch(publicationRepositoryProvider),
    media: ref.watch(audioMediaProvider),
    onProgressSaved: (id) {
      if (ref.mounted) ref.invalidate(readingProgressProvider(id));
    },
  );
  final media = ref.watch(sharedPlaybackMediaProvider);
  final sessions = ref.watch(audiobookshelfSessionsProvider);
  unawaited(sessions.flush());
  final subscription = controller.changes.listen(sessions.observe);
  ref.onDispose(() => unawaited(subscription.cancel()));
  final interrupt = controller.interrupt;
  media.interruptAudio = interrupt;
  ref.onDispose(() {
    if (media.interruptAudio == interrupt) media.interruptAudio = null;
    unawaited(controller.close());
  });
  return controller;
});
final audioPlaybackProvider = StreamProvider<AudioPlayback>((ref) async* {
  final controller = ref.watch(audioControllerProvider);
  await controller.initialize();
  yield controller.state;
  yield* controller.changes;
});
final mediaOverlayProgressRepositoryProvider =
    Provider<MediaOverlayProgressRepository>(
      (ref) => SharedPreferencesMediaOverlayProgress(),
    );
final mediaOverlayEngineProvider = Provider<AudioEngine>(
  (ref) => JustAudioEngine(),
);
final mediaOverlayCacheRootProvider = Provider<Future<Uri> Function()>(
  (ref) =>
      () async => Directory(
        '${(await getTemporaryDirectory()).path}/fbooks/media-overlays',
      ).uri,
);
final mediaOverlayControllerProvider = Provider<MediaOverlayController>((ref) {
  final shared = ref.watch(sharedPlaybackMediaProvider);
  final controller = MediaOverlayController(
    engine: ref.watch(mediaOverlayEngineProvider),
    inspector: ref.watch(audioFileInspectorProvider),
    progress: ref.watch(mediaOverlayProgressRepositoryProvider),
    publications: ref.watch(publicationRepositoryProvider),
    sessions: ref.watch(flowReadingSessionFactoryProvider),
    media: shared.overlay,
    cacheRoot: ref.watch(mediaOverlayCacheRootProvider),
  );
  final interrupt = controller.interrupt;
  shared.interruptOverlay = interrupt;
  ref.onDispose(() {
    if (shared.interruptOverlay == interrupt) shared.interruptOverlay = null;
    unawaited(controller.close());
  });
  return controller;
});
final mediaOverlayPlaybackProvider = StreamProvider<MediaOverlayPlayback>((
  ref,
) async* {
  final controller = ref.watch(mediaOverlayControllerProvider);
  await controller.initialize();
  yield controller.state;
  yield* controller.changes;
});
final speechControllerProvider = Provider<SpeechController>((ref) {
  final controller = SpeechController(
    engine: ref.watch(speechEngineProvider),
    onlineEngines: {
      SpeechSource.edge: ref.watch(edgeSpeechEngineProvider),
      SpeechSource.mimo: ref.watch(mimoSpeechEngineProvider),
    },
    repository: ref.watch(speechPlaybackRepositoryProvider),
    media: ref.watch(speechMediaProvider),
    closeMediaOnDispose: false,
    publications: ref.watch(publicationRepositoryProvider),
    sessions: ref.watch(flowReadingSessionFactoryProvider),
  );
  final media = ref.watch(sharedPlaybackMediaProvider);
  final interrupt = controller.interrupt;
  media.interruptSpeech = interrupt;
  ref.onDispose(() {
    if (media.interruptSpeech == interrupt) media.interruptSpeech = null;
    unawaited(controller.close());
  });
  return controller;
});
final speechPlaybackProvider = StreamProvider<SpeechPlayback>((ref) async* {
  final controller = ref.watch(speechControllerProvider);
  await controller.initialize();
  yield controller.state;
  yield* controller.changes;
});

final transferTasksProvider = Provider<TransferTasks>((ref) {
  final tasks = TransferTasks();
  ref.onDispose(() => unawaited(tasks.close()));
  return tasks;
});
final transferTasksStateProvider = StreamProvider<List<TransferTask>>((
  ref,
) async* {
  final tasks = ref.watch(transferTasksProvider);
  yield tasks.tasks;
  yield* tasks.changes;
});
final trackedDownloadsProvider = Provider<TrackedDownloads>(
  (ref) => TrackedDownloads(
    tasks: ref.watch(transferTasksProvider),
    opdsImporter: () => ref.read(opdsAcquisitionImporterProvider),
    mansouImporter: () => ref.read(mansouDownloadImporterProvider),
    audioImporter: () => ref.read(audiobookshelfImporterProvider),
    ebooks: () => ref.read(audiobookshelfEbooksProvider),
    remoteFileImporter: (kind) => ref.read(remoteFileImporterProvider(kind)),
    kavitaImporter: () => ref.read(kavitaImporterProvider),
    pluginImporter: (book, token, progress) => ref
        .read(pluginImporterProvider)
        .acquire(book, token, onProgress: progress),
    urlImporter: () => ref.read(publicationUrlImporterProvider),
  ),
);

final wifiImportWorkerProvider = Provider<WifiImportWorker>((ref) {
  final worker = WifiImportWorker(
    transfer: ref.watch(wifiTransferProvider),
    opener: ref.watch(openSystemPublicationsProvider),
    coordinator: ref.watch(publicationImportCoordinatorProvider),
    tasks: ref.watch(transferTasksProvider),
  );
  worker.start();
  ref.onDispose(() => unawaited(worker.close()));
  return worker;
});

final availableStorageBytesProvider = Provider<Future<int?> Function(String)>(
  (ref) => availableStorageBytes,
);

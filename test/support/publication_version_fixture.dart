import 'package:drift/native.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_version.dart';

class PublicationVersionFixture {
  final database = LocalDatabase.forTesting(NativeDatabase.memory());
  late final repository = DriftPublicationVersionRepository(database);
  late final publications = DriftPublicationRepository(database);
  late final annotations = DriftReadingAnnotationRepository(database);
  final files = VersionWidgetFiles();
  final sessions = PublicationVersionSessions();
  late final service = PublicationVersions(
    repository: repository,
    publications: publications,
    files: files,
    sessions: sessions,
  );
  late final Publication publication;
  static final oldHash = List.filled(64, 'a').join();
  static final newHash = List.filled(64, 'b').join();
  static TextOffsetLocator range(int start) => TextOffsetLocator(
    chapterIndex: 0,
    offset: 0,
    chapterId: 'body',
    textRange: TextRange(
      chapterKey: 'body',
      revision: 'revision',
      start: start,
      end: start + 12,
    ),
  );

  Future<void> seed() async {
    await database.customStatement(
      "INSERT INTO stored_library_sources (id,kind,name,created_at) VALUES ('local','local','Local',0)",
    );
    await database.customStatement(
      "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('book','local','Versioned book','text',0,0)",
    );
    for (final (id, hash, time) in [('old', oldHash, 0), ('new', newHash, 1)]) {
      await database.customStatement(
        'INSERT INTO stored_publication_versions (id,publication_id,format,source_sha256,location,file_name,byte_length,created_at) VALUES (?,?,?,?,?,?,?,?)',
        [
          id,
          'book',
          'text',
          hash,
          'file:///owned/$id/source.txt',
          '$id.txt',
          2048,
          time,
        ],
      );
    }
    await database.customStatement(
      "INSERT INTO stored_publication_version_heads (publication_id,version_id,generation) VALUES ('book','new',2)",
    );
    await database.customStatement(
      "INSERT INTO stored_publication_assets (id,publication_id,kind,location,created_at) VALUES ('version-new','book','managedFile','file:///owned/new/source.txt',1)",
    );
    final locator = ReadingLocatorCodec.encode(range(0));
    await database.customStatement(
      'INSERT INTO stored_reading_annotations (id,publication_id,locator_type,locator_value,quote,color,note,created_at,updated_at) VALUES (?,?,?,?,?,?,?,?,?)',
      [
        'note',
        'book',
        locator.type,
        locator.value,
        'Original quote',
        'blue',
        'Original note',
        0,
        0,
      ],
    );
    publication = (await publications.findById('book'))!;
  }
}

/// Widget 测试只替代文件边界；版本事务和迁移规则仍使用正式实现。
class VersionWidgetFiles implements PublicationVersionFiles {
  final removed = <Uri>[];
  @override
  Future<bool> owns(Uri location) async =>
      location.scheme == 'file' && location.path.startsWith('/owned/');
  @override
  Future<Uri> target(String id, String fileName) async =>
      Uri.file('/owned/$id/source.txt');
  @override
  Future<PublicationVersionFileLease> acquire(String id) async => _Lease();
  @override
  Future<PublicationVersionFileLease> acquireFor(Uri location) async =>
      _Lease();
  @override
  Future<({String sha256, int byteLength})> prepare({
    required Uri target,
    required LocalPublicationCandidate input,
    required PublicationFormat format,
    void Function()? checkCancelled,
  }) async => throw UnimplementedError('This fixture does not import files');
  @override
  Future<void> remove(Uri location) async => removed.add(location);
  @override
  Future<bool> verify(PublicationVersion version) async =>
      version.location != null;
}

class _Lease implements PublicationVersionFileLease {
  @override
  Future<void> release() async {}
}

class CancelVersionPicker implements LocalPublicationPicker {
  @override
  Future<List<LocalPublicationCandidate>> pick() async => [];
  @override
  Future<LocalPublicationCandidate?> pickReplacement(
    PublicationFormat format,
  ) async => null;
}

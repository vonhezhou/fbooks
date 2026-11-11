import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_credentials_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class FakeLibrarySourceRepository implements LibrarySourceRepository {
  final items = <LibrarySource>[];
  bool failSave = false;
  bool failDelete = false;
  bool failList = false;

  @override
  Future<List<LibrarySource>> listSources() async {
    if (failList) throw StateError('storage unavailable');
    return List.of(items);
  }

  @override
  Future<void> save(LibrarySource source) async {
    if (failSave) throw StateError('storage unavailable');
    items.removeWhere((item) => item.id == source.id);
    items.add(source);
  }

  @override
  Future<void> delete(String sourceId) async {
    if (failDelete) throw StateError('storage unavailable');
    items.removeWhere((item) => item.id == sourceId);
  }
}

class FakeOpdsCredentialsRepository implements OpdsCredentialsRepository {
  final values = <String, OpdsCredentials>{};
  bool failLoad = false;
  bool failWrite = false;

  @override
  Future<OpdsCredentials?> load(String sourceId) async {
    if (failLoad) throw StateError('secure storage unavailable');
    return values[sourceId];
  }

  @override
  Future<void> save(String sourceId, OpdsCredentials credentials) async {
    if (failWrite) throw StateError('secure storage unavailable');
    values[sourceId] = credentials;
  }

  @override
  Future<void> delete(String sourceId) async {
    if (failWrite) throw StateError('secure storage unavailable');
    values.remove(sourceId);
  }
}

class FakePublicationRepository implements PublicationRepository {
  final items = <Publication>[];

  @override
  Future<List<Publication>> listPublications() async => List.of(items);

  @override
  Stream<List<Publication>> watchPublications() => Stream.value(List.of(items));

  @override
  Future<Publication?> findById(PublicationId id) async => null;

  @override
  Future<Publication?> findByAssetLocation(Uri location) async => null;

  @override
  Future<void> save(Publication publication) async => items.add(publication);

  @override
  Future<void> delete(PublicationId id) async =>
      items.removeWhere((item) => item.id == id);
}

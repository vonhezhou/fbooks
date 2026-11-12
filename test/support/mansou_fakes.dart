import 'dart:async';
import 'dart:typed_data';

import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';

import 'opds_fakes.dart';

class MemoryMansouTokens implements MansouTokenRepository {
  final values = <String, String>{};
  bool failWrite = false;
  bool failLoad = false;

  @override
  Future<String?> load(String sourceId) async {
    if (failLoad) throw StateError('secure storage unavailable');
    return values[sourceId];
  }

  @override
  Future<void> save(String sourceId, String? token) async {
    if (failWrite) throw StateError('secure storage unavailable');
    if (token == null) {
      values.remove(sourceId);
    } else {
      values[sourceId] = token;
    }
  }
}

class FakeMansouClient implements MansouClient {
  List<MansouDownload> downloads = [];
  List<int> bytes = [1, 2, 3];
  int? contentLength;
  Object? error;
  int exportCount = 0;
  String? lastToken;

  @override
  Future<List<MansouDownload>> listDownloads(
    LibrarySource source, {
    String? token,
  }) async {
    lastToken = token;
    if (error case final error?) throw error;
    return downloads;
  }

  @override
  Future<MansouExport> export(
    LibrarySource source,
    MansouDownload download,
    PublicationFormat format, {
    String? token,
    MansouImportCancellation? cancellation,
  }) async {
    lastToken = token;
    exportCount++;
    if (error case final error?) throw error;
    return MansouExport(
      bytes: Stream.value(Uint8List.fromList(bytes)),
      contentLength: contentLength ?? bytes.length,
    );
  }
}

class MemoryMansouPublications extends FakePublicationRepository {
  final _changes = StreamController<List<Publication>>.broadcast();
  bool failSave = false;

  @override
  Future<Publication?> findById(PublicationId id) async =>
      items.where((item) => item.id == id).firstOrNull;

  @override
  Future<Publication?> findByAssetLocation(Uri location) async => items
      .where((item) => item.assets.any((asset) => asset.location == location))
      .firstOrNull;

  @override
  Future<void> save(Publication publication) async {
    if (failSave) throw StateError('database unavailable');
    items.removeWhere((item) => item.id == publication.id);
    items.add(publication);
    _changes.add(List.of(items));
  }

  @override
  Stream<List<Publication>> watchPublications() async* {
    yield List.of(items);
    yield* _changes.stream;
  }

  Future<void> close() => _changes.close();
}

class MemoryMansouAssets implements ManagedAssetStore {
  final files = <Uri, Uint8List>{};
  final deleted = <Uri>[];

  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final collected = BytesBuilder(copy: false);
    await for (final chunk in bytes) {
      collected.add(chunk);
    }
    final uri = Uri.file('/managed/$assetId.$fileName');
    files[uri] = collected.takeBytes();
    return uri;
  }

  @override
  Future<void> delete(Uri location) async {
    files.remove(location);
    deleted.add(location);
  }
}

class FakeMansouInspector implements PublicationFormatInspector {
  PublicationInspection? inspection;

  @override
  bool supports(PublicationFormat format) => true;

  @override
  Future<PublicationInspection?> inspect({
    required PublicationFormat format,
    required Uri location,
  }) async => inspection;
}

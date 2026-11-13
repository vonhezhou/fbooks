import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class SystemFileOpenRequest {
  const SystemFileOpenRequest({required this.id, required this.locations});

  final String id;
  final List<Uri> locations;
}

abstract interface class SystemFileOpenSource {
  Stream<void> get changes;
  Future<List<SystemFileOpenRequest>> takePending();
  Future<void> finish(String id);
}

class EmptySystemFileOpenSource implements SystemFileOpenSource {
  const EmptySystemFileOpenSource();

  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<List<SystemFileOpenRequest>> takePending() async => const [];
  @override
  Future<void> finish(String id) async {}
}

class SystemFileOpenResult {
  const SystemFileOpenResult({required this.summary, this.publication});

  final LocalPublicationImportResult summary;
  final Publication? publication;
}

class OpenSystemPublications {
  const OpenSystemPublications(this.importer, this.repository);

  final LocalPublicationDropImporter importer;
  final PublicationRepository repository;

  Future<SystemFileOpenResult?> open(SystemFileOpenRequest request) async {
    final imported = <Publication>[];
    final duplicates = <LocalPublicationCandidate>[];
    final unsupported = <LocalPublicationCandidate>[];
    Publication? single;
    for (final location in request.locations) {
      if (location.scheme != 'file' || location.path.isEmpty) {
        throw const FormatException('System opening requires local files');
      }
      final existing = await repository.findByAssetLocation(location);
      if (existing != null &&
          existing.format != PublicationFormat.comicDirectory &&
          existing.assets.any(
            (asset) =>
                asset.location == location &&
                asset.kind != PublicationAssetKind.coverImage,
          )) {
        duplicates.add(
          LocalPublicationCandidate(
            fileName: location.pathSegments.last,
            location: location,
          ),
        );
        single = existing;
        continue;
      }
      final result = await importer.import([
        LocalPublicationDrop(location: location),
      ]);
      if (result == null) continue;
      imported.addAll(result.imported);
      duplicates.addAll(result.duplicates);
      unsupported.addAll(result.unsupported);
      single = result.imported.firstOrNull;
      if (single == null && result.duplicates.length == 1) {
        single = await repository.findByAssetLocation(
          result.duplicates.single.location,
        );
      }
    }
    if (imported.isEmpty && duplicates.isEmpty && unsupported.isEmpty) {
      return null;
    }
    return SystemFileOpenResult(
      summary: LocalPublicationImportResult(
        imported: imported,
        duplicates: duplicates,
        unsupported: unsupported,
      ),
      publication: request.locations.length == 1 ? single : null,
    );
  }
}

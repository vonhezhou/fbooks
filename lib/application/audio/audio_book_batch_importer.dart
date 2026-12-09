import 'package:fbooks/application/audio/audio_metadata.dart';
import 'package:fbooks/application/audio/local_audio_importer.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:uuid/uuid.dart';

/// 明确归书的批量导入：先暂存全部资源，再一次提交书籍与音轨。
class AudioBookBatchImporter {
  const AudioBookBatchImporter({
    required this.publications,
    required this.tracks,
    required this.importer,
    required this.metadata,
    required this.covers,
    required this.transaction,
    required this.prepareTarget,
  });
  final PublicationRepository publications;
  final AudioTrackRepository tracks;
  final LocalAudioImporter importer;
  final AudioMetadataReader metadata;
  final PublicationCoverStore covers;
  final Future<void> Function(String) prepareTarget;
  final Future<void> Function(Future<void> Function()) transaction;

  Future<Publication> import(
    List<AudioImportCandidate> candidates, {
    String? targetId,
    String? title,
  }) async {
    if (candidates.isEmpty ||
        (targetId == null && (title == null || title.trim().isEmpty))) {
      throw ArgumentError('Select files and a book title');
    }
    if (targetId != null) await prepareTarget(targetId);
    final id = targetId ?? const Uuid().v4();
    final staged = await importer.stage(id, candidates);
    PublicationAsset? cover;
    var committed = false;
    late Publication result;
    try {
      var book = targetId == null ? null : await publications.findById(id);
      if (targetId != null && book?.format != PublicationFormat.audio) {
        throw StateError('Target audiobook no longer exists');
      }
      final tags = await metadata.read(staged.first.location!);
      book ??= Publication(
        id: id,
        source: const LibrarySource(
          id: 'local-library',
          kind: LibrarySourceKind.local,
          name: 'Local library',
        ),
        title: title!.trim(),
        format: PublicationFormat.audio,
        authors: tags.authors,
        series: tags.series,
        seriesNumber: tags.seriesNumber,
        userMetadata: PublicationMetadataOverrides(
          values: {PublicationMetadataField.title: title.trim()},
        ),
        assets: [
          PublicationAsset(
            id: staged.first.id,
            publicationId: id,
            kind: PublicationAssetKind.managedFile,
            location: staged.first.location!,
          ),
        ],
      );
      if (book.coverUri == null &&
          !book.assets.any((a) => a.kind == PublicationAssetKind.coverImage)) {
        var payload = tags.cover;
        for (final track in staged.skip(1)) {
          if (payload != null) break;
          payload = (await metadata.read(track.location!)).cover;
        }
        if (payload != null) {
          cover = await covers.save(publication: book, payload: payload);
        }
      }
      await transaction(() async {
        final current = targetId == null
            ? book!
            : await publications.findById(id);
        if (current == null || current.format != PublicationFormat.audio) {
          throw StateError('Target audiobook changed during import');
        }
        var updated = current;
        if (cover != null &&
            current.coverUri == null &&
            !current.assets.any(
              (a) => a.kind == PublicationAssetKind.coverImage,
            )) {
          updated = covers.replace(current, cover);
        }
        if (targetId == null || updated != current) {
          await publications.save(updated);
        }
        final existing = await tracks.list(id);
        final resume = await tracks.resumeTrack(id);
        final next =
            existing.fold<int>(
              -1,
              (value, track) =>
                  (track.order ?? -1) > value ? track.order! : value,
            ) +
            1;
        final ordered = [
          for (var i = 0; i < staged.length; i++)
            staged[i].copyWith(order: next + i),
        ];
        if (targetId == null) {
          await tracks.attachPrimary(
            ordered.first.copyWith(
              id: '$id:primary-audio',
              assetId: staged.first.id,
              isPrimary: true,
            ),
          );
        }
        await tracks.add(ordered);
        if (targetId != null && resume != null) {
          await tracks.saveProgress(
            resume.id,
            revision: resume.revision,
            position: resume.position,
            duration: resume.duration,
            rate: resume.rate,
          );
        }
        result = (await publications.findById(id))!;
      });
      committed = true;
      final owned = result.assets.map((a) => a.location).toSet();
      await importer.discard(
        staged.where((t) => !owned.contains(t.location)).toList(),
      );
      if (cover != null && !owned.contains(cover.location)) {
        await importer.files.delete(cover.location);
      }
      return result;
    } finally {
      if (!committed) {
        await importer.discard(staged);
        if (cover != null) await importer.files.delete(cover.location);
      }
    }
  }
}

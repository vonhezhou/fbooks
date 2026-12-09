import 'package:fbooks/application/audio/audio_metadata.dart';

import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;
import 'package:uuid/uuid.dart';

class AudioImportCandidate {
  const AudioImportCandidate(this.location, this.fileName);
  final Uri location;
  final String fileName;
}

abstract interface class LocalAudioPicker {
  Future<List<AudioImportCandidate>> pick();
}

class LocalAudioImporter {
  LocalAudioImporter({
    required this.tracks,
    required this.files,
    required this.inspector,
    this.metadataReader,
  });
  final AudioTrackRepository tracks;
  final ManagedAssetStore files;
  final AudioFileInspector inspector;
  final AudioMetadataReader? metadataReader;
  static const extensions = ['mp3', 'm4a', 'm4b'];

  // 暂存和数据库提交分开，避免复制大文件时长期持有写事务。
  Future<List<AudioTrack>> stage(
    String publicationId,
    List<AudioImportCandidate> candidates,
  ) async {
    final staged = <AudioTrack>[];
    final copies = <Uri>[];
    try {
      for (final candidate in candidates) {
        final extension = path
            .extension(candidate.fileName)
            .toLowerCase()
            .replaceFirst('.', '');
        if (!extensions.contains(extension) ||
            candidate.location.scheme != 'file') {
          throw ArgumentError('Unsupported audio file');
        }
        final id = const Uuid().v4();
        final location = await files.save(
          assetId: id,
          fileName: candidate.fileName,
          bytes: File.fromUri(candidate.location)
              .openRead()
              .map(Uint8List.fromList),
        );
        copies.add(location);
        final duration = await inspector.inspect(location);
        final revision = await inspector.revision(location);
        final metadata = await metadataReader?.read(location);
        staged.add(
          AudioTrack(
            id: id,
            publicationId: publicationId,
            title:
                metadata?.title ??
                path.basenameWithoutExtension(candidate.fileName),
            order: metadata?.trackNumber == null
                ? null
                : ((metadata?.discNumber ?? 1) - 1) * 100000 +
                      metadata!.trackNumber!,
            location: location,
            sourceLocation: candidate.location,
            revision: revision,
            duration: duration,
          ),
        );
      }
      return staged;
    } catch (_) {
      for (final copy in copies) {
        await _clean(copy);
      }
      rethrow;
    }
  }

  Future<List<AudioTrack>> import(
    String publicationId,
    List<AudioImportCandidate> candidates,
  ) async {
    final staged = await stage(publicationId, candidates);
    try {
      return await commit(staged);
    } catch (_) {
      await discard(staged);
      rethrow;
    }
  }

  Future<List<AudioTrack>> commit(List<AudioTrack> staged) async {
    if (staged.isEmpty) return [];
    final publicationId = staged.first.publicationId;
    final repairs = <String, Uri?>{};
    final revisions = staged.map((track) => track.revision).toSet();
    for (final old in (await tracks.list(
      publicationId,
    )).where((track) => revisions.contains(track.revision))) {
      try {
        if (old.location == null ||
            await inspector.revision(old.location!) != old.revision) {
          repairs[old.id] = old.location;
        }
      } catch (_) {
        repairs[old.id] = old.location;
      }
    }
    final imported = await tracks.add(staged, repairLocations: repairs);
    final owned = imported.map((track) => track.location).toSet();
    for (final copy
        in staged
            .map((track) => track.location!)
            .where((copy) => !owned.contains(copy))) {
      await _clean(copy);
    }
    for (final old in repairs.entries) {
      if (old.value != null &&
          imported.any(
            (track) => track.id == old.key && track.location != old.value,
          )) {
        await _clean(old.value!);
      }
    }
    return imported;
  }

  Future<void> discard(List<AudioTrack> staged) async {
    for (final track in staged) {
      if (track.location case final location?) {
        await _clean(location);
      }
    }
  }

  Future<void> _clean(Uri location) async {
    try {
      await files.delete(location);
    } catch (error, stack) {
      Logger('AudioImport').warning(
        'Unable to clean unused audio resource',
        error.runtimeType,
        stack,
      );
    }
  }
}

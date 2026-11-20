import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:path/path.dart' as path;

class LocalFlowConversionArtifacts implements FlowConversionArtifactRepository {
  LocalFlowConversionArtifacts(
    this.root, {
    Future<void> Function(File, Uint8List)? write,
  }) : _write = write ?? _writeFile;
  final Directory root;
  final Future<void> Function(File, Uint8List) _write;
  static const maxManifestBytes = 16 * 1024 * 1024;
  static final _snapshotName = RegExp(r'^[a-f0-9]{64}-[A-Za-z0-9]{6,64}$');

  static Future<void> _writeFile(File file, Uint8List bytes) async {
    await file.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<FlowConversionArtifact?> load(FlowConversionKey key) async {
    try {
      _validateKey(key);
      final directory = _directory(key);
      if (!await _isDirectory(root) || !await _isDirectory(directory)) {
        return null;
      }
      final head = await _read(File(path.join(directory.path, 'head')), 128);
      if (head == null) return null;
      final name = utf8.decode(head);
      if (!_snapshotName.hasMatch(name)) return null;
      final snapshot = Directory(path.join(directory.path, name));
      if (!await _isDirectory(snapshot)) return null;
      final manifest = await _read(
        File(path.join(snapshot.path, 'manifest.json')),
        maxManifestBytes,
      );
      final bytes = await _read(
        File(path.join(snapshot.path, 'document.json')),
        FlowDocumentCodec.maxFileBytes,
      );
      if (manifest == null ||
          bytes == null ||
          !name.startsWith('${_bundleDigest(bytes, manifest)}-')) {
        return null;
      }
      final source = utf8.decode(manifest);
      FlowDocumentCodec.validateJsonNesting(source);
      final decoded = jsonDecode(source) as Map<String, dynamic>;
      _keys(decoded, {
        'version',
        'key',
        'documentDigest',
        'anchors',
        'footnotes',
        'notices',
        'unavailableResources',
        'chapterKeyPrefixes',
      });
      if (decoded['version'] != 2 ||
          jsonEncode(decoded['key']) != jsonEncode(_key(key)) ||
          decoded['documentDigest'] != sha256.convert(bytes).toString()) {
        return null;
      }
      final document = FlowDocumentCodec().decode(bytes);
      final book = ConvertedFlowBook(
        chapterKeyPrefixes: Map<String, String>.unmodifiable(
          (decoded['chapterKeyPrefixes'] as Map<String, dynamic>).map(
            (key, value) => MapEntry(key, value as String),
          ),
        ),
        document: document,
        anchors: List.unmodifiable(
          (decoded['anchors'] as List).map(
            (chapter) => Map<String, List<int>>.unmodifiable(
              (chapter as Map<String, dynamic>).map(
                (name, offsets) => MapEntry(
                  name,
                  List<int>.unmodifiable((offsets as List).cast<int>()),
                ),
              ),
            ),
          ),
        ),
        footnotes: List.unmodifiable(
          (decoded['footnotes'] as List).map(
            (chapter) => Map<String, FlowFootnote>.unmodifiable(
              (chapter as Map<String, dynamic>).map(
                (name, note) =>
                    MapEntry(name, _readFootnote(note as Map<String, dynamic>)),
              ),
            ),
          ),
        ),
      );
      final artifact = FlowConversionArtifact(
        key: key,
        book: book,
        notices: Map.unmodifiable(
          (decoded['notices'] as Map<String, dynamic>).map(
            (name, values) => MapEntry(
              name,
              List<String>.unmodifiable((values as List).cast<String>()),
            ),
          ),
        ),
        unavailableResources: Set<String>.unmodifiable(
          (decoded['unavailableResources'] as List).cast<String>(),
        ),
      );
      _validateArtifact(artifact);
      return artifact;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode == 2) return null;
      rethrow;
    }
  }

  @override
  Future<void> publish(
    FlowConversionArtifact artifact, {
    bool Function()? isCancelled,
  }) async {
    void checkCancelled() {
      if (isCancelled?.call() == true) throw const FlowConversionCancelled();
    }

    checkCancelled();
    _validateArtifact(artifact);
    final bytes = FlowDocumentCodec().encode(artifact.book.document);
    final metadata = _manifest(artifact, sha256.convert(bytes).toString());
    if (metadata.length > maxManifestBytes) {
      throw const FormatException('Flow conversion metadata budget exceeded');
    }
    checkCancelled();
    final directory = _directory(artifact.key);
    for (final entry in [root, directory]) {
      final type = await FileSystemEntity.type(entry.path, followLinks: false);
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.directory) {
        throw const FormatException('Invalid conversion directory');
      }
    }
    await directory.create(recursive: true);
    final stage = await directory.createTemp('.stage-');
    Directory? promoted;
    File? pendingHead;
    var published = false;
    try {
      checkCancelled();
      await _write(File(path.join(stage.path, 'document.json')), bytes);
      checkCancelled();
      await _write(File(path.join(stage.path, 'manifest.json')), metadata);
      checkCancelled();
      final suffix = path.basename(stage.path).substring('.stage-'.length);
      final name = '${_bundleDigest(bytes, metadata)}-$suffix';
      promoted = await stage.rename(path.join(directory.path, name));
      checkCancelled();
      pendingHead = File(path.join(directory.path, '.head-$suffix'));
      await _write(pendingHead, Uint8List.fromList(utf8.encode(name)));
      checkCancelled();
      // 只在全部字节就绪后替换小指针；旧快照保持不变，读者不会看见半份产物。
      await pendingHead.rename(path.join(directory.path, 'head'));
      published = true;
    } finally {
      if (await stage.exists()) await stage.delete(recursive: true);
      if (pendingHead != null && await pendingHead.exists()) {
        await pendingHead.delete();
      }
      if (!published && promoted != null && await promoted.exists()) {
        final head = await _read(File(path.join(directory.path, 'head')), 128);
        if (head == null || utf8.decode(head) != path.basename(promoted.path)) {
          await promoted.delete(recursive: true);
        }
      }
    }
  }

  Directory _directory(FlowConversionKey key) => Directory(
    path.join(
      root.path,
      sha256.convert(utf8.encode(jsonEncode(_key(key)))).toString(),
    ),
  );

  Future<bool> _isDirectory(Directory directory) async =>
      await FileSystemEntity.type(directory.path, followLinks: false) ==
      FileSystemEntityType.directory;

  Future<Uint8List?> _read(File file, int maxBytes) async {
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file || await file.length() > maxBytes) {
      throw const FormatException('Invalid conversion file');
    }
    final buffer = BytesBuilder(copy: false);
    await for (final chunk in file.openRead()) {
      if (buffer.length + chunk.length > maxBytes) {
        throw const FormatException('Conversion file budget exceeded');
      }
      buffer.add(chunk);
    }
    return buffer.takeBytes();
  }

  String _bundleDigest(Uint8List document, Uint8List metadata) => sha256
      .convert(
        utf8.encode('${sha256.convert(document)}:${sha256.convert(metadata)}'),
      )
      .toString();

  Map<String, Object> _key(FlowConversionKey key) => {
    'publicationId': key.publicationId,
    'assetId': key.assetId,
    'sourceDigest': key.sourceDigest,
    'converterVersion': key.converterVersion,
    'profileVersion': key.profileVersion,
    'documentVersion': key.documentVersion,
  };

  void _validateKey(FlowConversionKey key) {
    if (key.publicationId.isEmpty ||
        key.assetId.isEmpty ||
        key.sourceDigest.length != 64 ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(key.sourceDigest) ||
        key.converterVersion.isEmpty ||
        key.profileVersion <= 0 ||
        key.documentVersion != FlowDocumentCodec.version) {
      throw const FormatException('Invalid conversion key');
    }
  }

  void _validateArtifact(FlowConversionArtifact artifact) {
    _validateKey(artifact.key);
    final book = artifact.book;
    final chapters = book.document.chapters;
    final chapterKeys = chapters.map((chapter) => chapter.sourceKey).toSet();
    if (book.chapterKeyPrefixes.entries.any(
      (entry) => entry.key.isEmpty || !chapterKeys.contains(entry.value),
    )) {
      throw const FormatException('Invalid conversion source trace');
    }
    if (book.document.publicationId != artifact.key.publicationId ||
        book.anchors.length != chapters.length ||
        book.footnotes.length != chapters.length) {
      throw const FormatException('Invalid conversion identity');
    }
    for (var i = 0; i < chapters.length; i++) {
      final length = FlowTextIndex(chapters[i]).text.length;
      for (final entry in book.anchors[i].entries) {
        if (entry.key.isEmpty ||
            entry.value.isEmpty ||
            entry.value.any((offset) => offset < 0 || offset > length)) {
          throw const FormatException('Invalid conversion anchor');
        }
      }
      for (final entry in book.footnotes[i].entries) {
        if (book.anchors[i][entry.key]?.length != 1) {
          throw const FormatException('Invalid conversion footnote');
        }
        for (final link in entry.value.links) {
          if (link.target.chapterIndex < 0 ||
              link.target.chapterIndex >= chapters.length) {
            throw const FormatException('Invalid footnote target');
          }
        }
      }
    }
  }

  Uint8List _manifest(FlowConversionArtifact artifact, String digest) =>
      Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'version': 2,
            'chapterKeyPrefixes': artifact.book.chapterKeyPrefixes,
            'key': _key(artifact.key),
            'documentDigest': digest,
            'anchors': artifact.book.anchors,
            'footnotes': [
              for (final chapter in artifact.book.footnotes)
                chapter.map(
                  (name, note) => MapEntry(name, {
                    'text': note.text,
                    'links': [
                      for (final link in note.links)
                        {
                          'label': link.label,
                          'chapterIndex': link.target.chapterIndex,
                          'anchor': link.target.anchor,
                          'isFootnote': link.target.isFootnote,
                        },
                    ],
                  }),
                ),
            ],
            'notices': artifact.notices,
            'unavailableResources': artifact.unavailableResources.toList(),
          }),
        ),
      );

  FlowFootnote _readFootnote(Map<String, dynamic> data) {
    _keys(data, {'text', 'links'});
    return FlowFootnote(
      text: data['text'] as String,
      links: List.unmodifiable(
        (data['links'] as List).map((raw) {
          final link = raw as Map<String, dynamic>;
          _keys(link, {'label', 'chapterIndex', 'anchor', 'isFootnote'});
          return FlowFootnoteLink(
            label: link['label'] as String,
            target: FlowLinkTarget(
              chapterIndex: link['chapterIndex'] as int,
              anchor: link['anchor'] as String?,
              isFootnote: link['isFootnote'] as bool,
            ),
          );
        }),
      ),
    );
  }

  void _keys(Map<String, dynamic> value, Set<String> expected) {
    if (value.length != expected.length ||
        !value.keys.every(expected.contains)) {
      throw const FormatException('Invalid conversion fields');
    }
  }
}

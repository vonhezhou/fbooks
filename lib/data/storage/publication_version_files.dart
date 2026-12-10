import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/data/reader/reader_sha256.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class LocalPublicationVersionFiles implements PublicationVersionFiles {
  LocalPublicationVersionFiles({
    Future<Directory> Function()? root,
    this.inspector,
  }) : _root = root ?? _defaultRoot;
  final Future<Directory> Function() _root;
  final PublicationFormatInspector? inspector;
  final _leases = <String>{};
  static final _activeFiles = <String>{};

  static Future<Directory> _defaultRoot() async => Directory(
    path.join(
      (await getApplicationSupportDirectory()).path,
      'fbooks',
      'library',
      'versions',
    ),
  );

  void _checkId(String id) {
    if (!RegExp(r'^[A-Za-z0-9-]{1,80}$').hasMatch(id)) {
      throw const FormatException('Invalid version ID');
    }
  }

  @override
  Future<Uri> target(String id, String fileName) async {
    _checkId(id);
    final extension = path.extension(fileName).toLowerCase();
    if (!RegExp(r'^\.[a-z0-9]{1,12}$').hasMatch(extension)) {
      throw const FormatException('Invalid version file extension');
    }
    return File(path.join((await _root()).path, id, 'source$extension')).uri;
  }

  Future<File> _owned(Uri location) async {
    if (location.scheme != 'file' ||
        location.hasQuery ||
        location.hasFragment ||
        location.hasAuthority && location.host.isNotEmpty) {
      throw const FormatException('Invalid version file location');
    }
    final root = await _root();
    if (path.normalize(location.toFilePath()) != location.toFilePath()) {
      throw const FormatException('Noncanonical version location');
    }
    if (await FileSystemEntity.type(root.path, followLinks: false) ==
        FileSystemEntityType.link) {
      throw const FormatException('Invalid version root');
    }
    await root.create(recursive: true);
    final relative = path.relative(location.toFilePath(), from: root.path);
    var pieces = path.split(relative);
    final restored = path.split(
      path.relative(location.toFilePath(), from: root.parent.parent.path),
    );
    final isRestored =
        restored.length == 5 &&
        restored[0] == 'backup-restores' &&
        RegExp(r'^[0-9a-f-]{36}$').hasMatch(restored[1]) &&
        restored[2] == 'versions';
    if (isRestored) pieces = restored.sublist(3);
    if (pieces.length != 2 ||
        !RegExp(r'^source\.[a-z0-9]{1,12}$').hasMatch(pieces.last)) {
      throw const FormatException('Version file is outside managed versions');
    }
    _checkId(pieces.first);
    final file = File.fromUri(location);
    final canonicalRoot = await (isRestored ? root.parent.parent : root)
        .resolveSymbolicLinks();
    final boundary = isRestored ? root.parent.parent : root;
    for (
      var parent = file.parent;
      path.normalize(parent.path) != path.normalize(boundary.path);
      parent = parent.parent
    ) {
      final type = await FileSystemEntity.type(parent.path, followLinks: false);
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.directory) {
        throw const FormatException('Invalid version ancestor');
      }
    }
    final parentType = await FileSystemEntity.type(
      file.parent.path,
      followLinks: false,
    );
    if (parentType != FileSystemEntityType.notFound &&
        (parentType != FileSystemEntityType.directory ||
            !path.isWithin(
              canonicalRoot,
              await file.parent.resolveSymbolicLinks(),
            ))) {
      throw const FormatException('Invalid version directory');
    }
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.file) {
      throw const FormatException('Invalid version file');
    }
    return file;
  }

  @override
  Future<PublicationVersionFileLease> acquire(String id) async {
    _checkId(id);
    if (!_leases.add(id)) throw const PublicationVersionConflict();
    RandomAccessFile? handle;
    String? activeKey;
    try {
      final root = await _root();
      if (await FileSystemEntity.type(root.path, followLinks: false) ==
          FileSystemEntityType.link) {
        throw const FormatException('Invalid version root');
      }
      await root.create(recursive: true);
      final key = path.join(await root.resolveSymbolicLinks(), id);
      if (!_activeFiles.add(key)) throw const PublicationVersionConflict();
      activeKey = key;
      final directory = Directory(path.join(root.path, '.leases'));
      final directoryType = await FileSystemEntity.type(
        directory.path,
        followLinks: false,
      );
      if (directoryType != FileSystemEntityType.notFound &&
          directoryType != FileSystemEntityType.directory) {
        throw const FormatException('Invalid version lease directory');
      }
      await directory.create(recursive: true);
      final lock = File(path.join(directory.path, id));
      final lockType = await FileSystemEntity.type(
        lock.path,
        followLinks: false,
      );
      if (lockType != FileSystemEntityType.notFound &&
          lockType != FileSystemEntityType.file) {
        throw const FormatException('Invalid version lease file');
      }
      handle = await lock.open(mode: FileMode.append);
      await handle.lock(FileLock.exclusive);
      return _VersionFileLease(handle, () {
        _leases.remove(id);
        _activeFiles.remove(key);
      });
    } catch (_) {
      await handle?.close();
      _leases.remove(id);
      if (activeKey != null) _activeFiles.remove(activeKey);
      rethrow;
    }
  }

  @override
  Future<PublicationVersionFileLease> acquireFor(Uri location) async {
    final file = await _owned(location);
    return acquire(path.basename(file.parent.path));
  }

  @override
  Future<({String sha256, int byteLength})> prepare({
    required Uri target,
    required LocalPublicationCandidate input,
    required PublicationFormat format,
    void Function()? checkCancelled,
  }) async {
    final file = await _owned(target);
    if (!_leases.contains(path.basename(file.parent.path))) {
      throw StateError('Version lease is required');
    }
    if (await file.exists()) {
      throw StateError('Version originals are immutable');
    }
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');
    // 恢复流程先清理残片；不覆盖另一次尚在发布的输入。
    if (await FileSystemEntity.type(part.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw StateError('Version staging file already exists');
    }
    Directory? bundleRoot;
    final output = await part.open(mode: FileMode.writeOnly);
    final result = _VersionDigestSink();
    ByteConversionSink? hash;
    var count = 0;
    try {
      checkCancelled?.call();
      var sourcePath = input.location.toFilePath();
      if (input.resourceRoot != null) {
        bundleRoot = await Directory.systemTemp.createTemp(
          'fbooks-version-document-',
        );
        final rootPath = input.resourceRoot!.toFilePath();
        final entryPath = sourcePath;
        final temporaryPath = bundleRoot.path;
        sourcePath = await Isolate.run(
          () => createLocalDocumentBundle(
            rootPath: rootPath,
            entryPath: entryPath,
            temporaryPath: temporaryPath,
          ),
        );
      }
      final source = File(sourcePath);
      hash = readerSha256(nativeEligible: await source.length() >= 1024 * 1024)
          .startChunkedConversion(result);
      await for (final bytes in source.openRead()) {
        checkCancelled?.call();
        hash.add(bytes);
        await output.writeFrom(bytes);
        count += bytes.length;
      }
      hash.close();
      hash = null;
      await output.flush();
    } finally {
      hash?.close();
      await output.close();
      await bundleRoot?.delete(recursive: true);
    }
    checkCancelled?.call();
    if (count == 0) throw const FormatException('Empty publication version');
    await inspector?.inspect(format: format, location: part.uri);
    checkCancelled?.call();
    await part.rename(file.path);
    return (sha256: result.digest!.toString(), byteLength: count);
  }

  @override
  Future<bool> owns(Uri location) async {
    try {
      await _owned(location);
      return true;
    } on FormatException {
      return false;
    }
  }

  @override
  Future<bool> verify(PublicationVersion version) async {
    final location = version.location;
    if (location == null) return false;
    if (!await owns(location)) return false;
    final file = await _owned(location);
    if (!await file.exists() || await file.length() != version.byteLength) {
      return false;
    }
    return (await readerSha256(
          nativeEligible: version.byteLength >= 1024 * 1024,
        ).bind(file.openRead()).single).toString() ==
        version.sha256;
  }

  @override
  Future<void> remove(Uri location) async {
    final file = await _owned(location);
    final id = path.basename(file.parent.path);
    if (!_leases.contains(id)) throw StateError('Version lease is required');
    for (final candidate in [File('${file.path}.part'), file]) {
      final type = await FileSystemEntity.type(
        candidate.path,
        followLinks: false,
      );
      if (type == FileSystemEntityType.file) {
        await candidate.delete();
      } else if (type != FileSystemEntityType.notFound) {
        throw const FormatException('Invalid version cleanup target');
      }
    }
    if (await file.parent.exists() && await file.parent.list().isEmpty) {
      await file.parent.delete();
    }
  }
}

class _VersionFileLease implements PublicationVersionFileLease {
  _VersionFileLease(this.file, this.onReleased);
  final RandomAccessFile file;
  final void Function() onReleased;
  bool _closed = false;
  @override
  Future<void> release() async {
    if (_closed) return;
    _closed = true;
    try {
      await file.unlock();
    } finally {
      await file.close();
      onReleased();
    }
  }
}

class _VersionDigestSink implements Sink<Digest> {
  Digest? digest;
  @override
  void add(Digest value) => digest = value;
  @override
  void close() {}
}

import 'package:fbooks/application/backup/library_backup.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';

enum BackupFailure {
  input,
  directory,
  credentials,
  exists,
  missing,
  tooLarge,
  invalid,
  unavailable,
  unconfirmed,
}

class BackupTarget {
  BackupTarget._(this.root, this.login, this.name);

  factory BackupTarget(String directory, RemoteFileLogin login, String name) {
    final root = webdavEndpoint(directory);
    if (root.path == '/' || login.user.contains(':')) {
      throw BackupFailure.directory;
    }
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,48}$').hasMatch(name)) {
      throw BackupFailure.input;
    }
    return BackupTarget._(root, login, name);
  }

  final Uri root;
  final RemoteFileLogin login;
  final String name;
  String get filename => 'fbooks-backup-v1-$name.bin';
}

abstract interface class BackupTransfer {
  Future<void> upload(BackupTarget target, String passphrase, Uri zip);
  Future<BackupRestorePlan> preview(
    BackupTarget target,
    String passphrase,
    Future<BackupRestorePlan> Function(Uri) inspect,
  );
}

class RemoteBackup {
  RemoteBackup(this.library, this.transfer, this.reservedDirectories);
  final LibraryBackup library;
  final BackupTransfer transfer;
  final Future<Iterable<Uri>> Function() reservedDirectories;

  Future<void> _check(BackupTarget target, String passphrase) async {
    if (passphrase.trim().runes.length < 12) {
      throw BackupFailure.input;
    }
    for (final uri in await reservedDirectories()) {
      if (uri.origin != target.root.origin) continue;
      final reserved = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
      if (reserved.startsWith(target.root.path) ||
          target.root.path.startsWith(reserved)) {
        throw BackupFailure.directory;
      }
    }
  }

  Future<void> upload(BackupTarget target, String passphrase) async {
    await _check(target, passphrase);
    if (passphrase == target.login.password) throw BackupFailure.input;
    final archive = await library.create(includeBooks: false);
    try {
      await transfer.upload(target, passphrase, archive);
    } finally {
      await library.discardExport(archive);
    }
  }

  Future<BackupRestorePlan> preview(
    BackupTarget target,
    String passphrase,
  ) async {
    await _check(target, passphrase);
    return transfer.preview(target, passphrase, library.inspect);
  }
}

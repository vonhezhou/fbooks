class BackupSummary {
  const BackupSummary({
    required this.publications,
    required this.annotations,
    required this.bookmarks,
    required this.files,
    required this.missingFiles,
    required this.bytes,
  });
  final int publications;
  final int annotations;
  final int bookmarks;
  final int files;
  final int missingFiles;
  final int bytes;
}

class BackupRestorePlan {
  const BackupRestorePlan({required this.id, required this.summary});
  final String id;
  final BackupSummary summary;
}

class BackupRestoreResult {
  const BackupRestoreResult({
    required this.addedBooks,
    required this.keptBooks,
    required this.settingsPending,
  });
  final int addedBooks;
  final int keptBooks;
  final bool settingsPending;
}

abstract interface class LibraryBackup {
  Future<Uri> create({required bool includeBooks});
  Future<BackupRestorePlan> inspect(Uri archive);
  Future<BackupRestoreResult> restore(String planId);
  Future<void> discardPlan(String planId);
  Future<void> discardExport(Uri archive);
  Future<void> recover();
}

enum BackupExportOutcome { saved, cancelled, shared }

abstract interface class BackupFileExchange {
  Future<Uri?> pick();
  Future<BackupExportOutcome> export(
    Uri archive, {
    required double x,
    required double y,
    required double width,
    required double height,
  });
}

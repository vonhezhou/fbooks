import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/application/plugins/plugin_source_manager.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/source_plugin_fixture.dart';
import '../../support/mansou_fakes.dart';
import '../../support/peer_database.dart';

void main() {
  test('插件定义随备份恢复，定义冲突保留现有连接且隔离凭据', () async {
    final root = await Directory.systemTemp.createTemp('fbooks-plugin-backup-');
    final sourceDb = LocalDatabase.forTesting(NativeDatabase.memory()),
        targetDb = PeerDatabase.memory();
    addTearDown(() async {
      await sourceDb.close();
      await targetDb.close();
      await root.delete(recursive: true);
    });
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final original = pluginSource(), updated = pluginSource(version: 2);
    final sources = DriftLibrarySourceRepository(sourceDb),
        targets = DriftLibrarySourceRepository(targetDb);
    await sources.save(original);
    await targets.save(updated);
    final tokens = MemoryMansouTokens()
      ..values[pluginCredentialKey(updated)] = 'current-token';
    final exporter = LocalLibraryBackup(
      sourceDb,
      root: () async => Directory('${root.path}/source'),
      temporary: () async => root,
      preferences: () async => preferences,
    );
    final importer = LocalLibraryBackup(
      targetDb,
      root: () async => Directory('${root.path}/target'),
      temporary: () async => root,
      preferences: () async => preferences,
    );
    final archive = await exporter.create(includeBooks: false);
    final plan = await importer.inspect(archive);
    await importer.restore(plan.id);
    final restored = await targets.listSources();
    expect(restored, hasLength(2));
    expect(
      restored.singleWhere((s) => s.id == updated.id).pluginManifest,
      updated.pluginManifest,
    );
    final copy = restored.singleWhere((s) => s.id != updated.id);
    expect(copy.pluginManifest, original.pluginManifest);
    expect(await tokens.load(pluginCredentialKey(copy)), isNull);
    expect(await tokens.load(pluginCredentialKey(updated)), 'current-token');
  });
}

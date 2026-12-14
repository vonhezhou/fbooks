import 'dart:convert';

import 'package:fbooks/application/plugins/plugin_source_manager.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/source_plugin_fixture.dart';
import '../../support/mansou_fakes.dart';
import '../../support/opds_fakes.dart';

void main() {
  late FakeLibrarySourceRepository sources;
  late MemoryMansouTokens tokens;
  late FakePublicationRepository books;
  late PluginSourceManager manager;
  setUp(() {
    sources = FakeLibrarySourceRepository();
    tokens = MemoryMansouTokens();
    books = FakePublicationRepository();
    manager = PluginSourceManager(sources, tokens, books, (action) => action());
  });
  test('相同插件多个连接独立凭据，更新保留身份并移除旧凭据', () async {
    final definition = jsonEncode(pluginDefinition());
    final a = await manager.save(
      definition: definition,
      endpoint: 'https://books.test/',
      token: 'alpha',
    );
    final b = await manager.save(
      definition: definition,
      endpoint: 'https://books.test/',
      token: 'beta',
    );
    expect(a.id, isNot(b.id));
    expect(await tokens.load(pluginCredentialKey(a)), 'alpha');
    final updated = await manager.save(
      definition: jsonEncode(pluginDefinition(version: 2)),
      endpoint: 'https://books.test/',
      token: 'new',
      previous: a,
    );
    expect(updated.id, a.id);
    expect(await tokens.load(pluginCredentialKey(a)), isNull);
    expect(await tokens.load(pluginCredentialKey(updated)), 'new');
    expect(await tokens.load(pluginCredentialKey(b)), 'beta');
  });
  test('失败保存补偿凭据，拒绝改插件身份、同版本改定义及改服务器', () async {
    final a = await manager.save(
      definition: jsonEncode(pluginDefinition()),
      endpoint: 'https://books.test/',
      token: 'alpha',
    );
    sources.failSave = true;
    await expectLater(
      manager.save(
        definition: a.pluginManifest!,
        endpoint: 'https://books.test/',
        token: 'new',
        previous: a,
      ),
      throwsStateError,
    );
    expect(await tokens.load(pluginCredentialKey(a)), 'alpha');
    sources.failSave = false;
    for (final definition in [
      {...pluginDefinition(), 'id': 'other.plugin'},
      {...pluginDefinition(), 'name': 'changed'},
    ]) {
      await expectLater(
        manager.save(
          definition: jsonEncode(definition),
          endpoint: 'https://books.test/',
          token: 'new',
          previous: a,
        ),
        throwsFormatException,
      );
    }
    await expectLater(
      manager.save(
        definition: a.pluginManifest!,
        endpoint: 'https://cdn.test/',
        token: 'new',
        previous: a,
      ),
      throwsFormatException,
    );
  });
  test('有书籍时移除失败并恢复凭据；无书籍时删除连接及凭据', () async {
    final a = await manager.save(
      definition: jsonEncode(pluginDefinition()),
      endpoint: 'https://books.test/',
      token: 'alpha',
    );
    books.items.add(
      Publication(
        id: 'b',
        source: a,
        title: 'Book',
        format: PublicationFormat.text,
      ),
    );
    await expectLater(manager.remove(a), throwsStateError);
    expect(await tokens.load(pluginCredentialKey(a)), 'alpha');
    books.items.clear();
    await manager.remove(a);
    expect(sources.items, isEmpty);
    expect(tokens.values, isEmpty);
  });
}

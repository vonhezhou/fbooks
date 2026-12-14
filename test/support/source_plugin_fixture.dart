import 'dart:convert';

import 'package:fbooks/application/plugins/source_plugin.dart';
import 'package:fbooks/domain/library/library_source.dart';

Map<String, Object?> pluginDefinition({
  String origin = 'https://books.test',
  int version = 1,
  bool auth = true,
}) => {
  'schema': 1,
  'id': 'test.books',
  'version': version,
  'name': 'Test Books',
  'origins': [origin, 'https://cdn.test'],
  'auth': auth ? 'bearer' : 'none',
  'browse': {
    'path': 'catalog',
    'items': '/items',
    'next': '/next',
    'query': {'page': '{page}'},
  },
  'search': {
    'path': 'search',
    'items': '/items',
    'next': '/next',
    'query': {'q': '{query}', 'page': '{page}'},
  },
  'details': {
    'path': 'book',
    'items': '',
    'query': {'id': '{id}'},
  },
  'fields': {
    'id': '/id',
    'title': '/title',
    'authors': '/authors',
    'format': '/format',
    'download': '/download',
  },
};
Map<String, Object?> pluginEntry({
  String id = 'b1',
  String download = 'files/b1.txt',
  String format = 'txt',
}) => {
  'id': id,
  'title': 'Fixture Book',
  'authors': ['Writer'],
  'format': format,
  'download': download,
};
LibrarySource pluginSource({
  String endpoint = 'https://books.test/',
  String id = 'connection',
  int version = 1,
  bool auth = true,
}) {
  final uri = Uri.parse(endpoint);
  return LibrarySource(
    id: id,
    kind: LibrarySourceKind.plugin,
    name: 'Test Books',
    endpoint: uri,
    pluginManifest: SourcePlugin.parse(
      jsonEncode(
        pluginDefinition(origin: uri.origin, version: version, auth: auth),
      ),
    ).json,
  );
}

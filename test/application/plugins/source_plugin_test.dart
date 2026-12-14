import 'dart:convert';

import 'package:fbooks/application/plugins/source_plugin.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/source_plugin_fixture.dart';

void main() {
  test('动态路径映射和查询值编码，不把作品ID解释为路径', () {
    final plugin = SourcePlugin.parse(jsonEncode(pluginDefinition()));
    final uri = plugin.search.uri(
      Uri.parse('https://books.test/api/'),
      keyword: 'a&token=x#y{id}{page}',
    );
    expect(uri.path, '/api/search');
    expect(uri.queryParameters['q'], 'a&token=x#y{id}{page}');
    expect(
      pluginPointer({
        'a/b': {
          '~x': [9],
        },
      }, '/a~1b/~0x/0'),
      9,
    );
    expect(pluginPointer({}, '/missing'), isNull);
  });
  test('拒绝脚本、未知schema、通配域、嵌入认证和越界请求模板', () {
    final invalid = [
      {...pluginDefinition(), 'script': 'execute()'},
      {...pluginDefinition(), 'schema': 2},
      {
        ...pluginDefinition(),
        'origins': ['file:///tmp'],
      },
      {
        ...pluginDefinition(),
        'origins': ['https://name:password@books.test'],
      },
      {
        ...pluginDefinition(),
        'search': {'path': '../secret', 'items': '/items'},
      },
      {
        ...pluginDefinition(),
        'search': {
          'path': 'catalog',
          'items': '/items',
          'query': {'q': '{eval}'},
        },
      },
      {
        ...pluginDefinition(),
        'fields': {
          'id': '/id',
          'title': '/title',
          'format': '~x',
          'download': '/download',
        },
      },
    ];
    for (final value in invalid) {
      expect(
        () => SourcePlugin.parse(jsonEncode(value)),
        throwsFormatException,
      );
    }
    final plugin = SourcePlugin.parse(jsonEncode(pluginDefinition()));
    for (final uri in [
      'https://evil.test/',
      'https://books.test:444/',
      'https://u:p@books.test/',
      'http://books.test/',
      'https://books.test/#x',
    ]) {
      expect(() => plugin.checkUri(Uri.parse(uri)), throwsFormatException);
    }
  });
  test('拒绝超预算定义，错误不携带输入正文', () {
    final input = 'SECRET${'x' * 65536}';
    try {
      SourcePlugin.parse(input);
      fail('accepted');
    } on FormatException catch (error) {
      expect(error.toString(), isNot(contains('SECRET')));
    }
  });
}

import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/opds/opds_catalog_client.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:xml/xml.dart';

final _logger = Logger('opds.catalog');

class HttpOpdsCatalogClient implements OpdsCatalogClient {
  HttpOpdsCatalogClient(this._client);

  final http.Client _client;

  @override
  Future<OpdsCatalog> fetch(
    Uri endpoint, {
    OpdsCredentials? credentials,
    Future<void>? abortTrigger,
  }) async {
    _logger.info('OPDS catalog request started.');
    endpoint = credentials?.url?.conceal(endpoint) ?? endpoint;
    try {
      final abort = Completer<void>();
      void cancel() {
        if (!abort.isCompleted) abort.complete();
      }

      abortTrigger?.then((_) => cancel());
      var effectiveEndpoint = endpoint;
      late http.Response response;
      for (var redirects = 0; ; redirects++) {
        final request =
            http.AbortableRequest(
                'GET',
                credentials?.url?.reveal(effectiveEndpoint) ??
                    effectiveEndpoint,
                abortTrigger: abort.future,
              )
              ..followRedirects = false
              ..headers.addAll({
                'Accept': 'application/opds+json, application/atom+xml, application/xml',
                if (credentials?.hasBasic == true &&
                    effectiveEndpoint.origin == endpoint.origin &&
                    (credentials?.url == null ||
                        effectiveEndpoint.origin == credentials!.url!.origin))
                  'Authorization': credentials!.authorizationHeader,
              });
        final streamed = await _client
            .send(request)
            .timeout(
              const Duration(seconds: 30),
              onTimeout: () {
                cancel();
                throw TimeoutException('OPDS request timed out');
              },
            );
        if ([301, 302, 303, 307, 308].contains(streamed.statusCode)) {
          await streamed.stream.drain<void>().timeout(
            const Duration(seconds: 30),
          );
          final location = streamed.headers['location'];
          if (redirects >= 5 || location == null) {
            throw const FormatException('Invalid OPDS redirect');
          }
          effectiveEndpoint = effectiveEndpoint.resolve(location);
          effectiveEndpoint =
              credentials?.url?.conceal(effectiveEndpoint) ?? effectiveEndpoint;
          if (!['http', 'https'].contains(effectiveEndpoint.scheme)) {
            throw const FormatException('Invalid OPDS redirect scheme');
          }
          continue;
        }
        response = await http.Response.fromStream(streamed).timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            cancel();
            throw TimeoutException('OPDS response timed out');
          },
        );
        break;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _logger.warning(
          'OPDS catalog request returned status=${response.statusCode}.',
        );
        throw http.ClientException(
          'OPDS server returned ${response.statusCode}',
          endpoint,
        );
      }

      final body = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
      final catalog = switch (body) {
        _ when body.startsWith('{') => _parseJsonCatalog(
          body,
          effectiveEndpoint,
        ),
        _ when body.startsWith('<') => _parseAtomCatalog(
          body,
          effectiveEndpoint,
        ),
        _ => throw const FormatException(
          'The OPDS response is neither JSON nor Atom XML',
        ),
      };
      _logger.info('OPDS catalog request completed.');
      final url = credentials?.url;
      if (url == null) return catalog;
      return OpdsCatalog(
        title: catalog.title,
        publications: [
          for (final book in catalog.publications)
            OpdsPublication(
              title: book.title,
              authors: book.authors,
              description: book.description,
              publishedAt: book.publishedAt,
              tags: book.tags,
              coverUri: book.coverUri == null
                  ? null
                  : url.conceal(book.coverUri!),
              acquisitions: [
                for (final item in book.acquisitions)
                  OpdsAcquisition(
                    href: url.conceal(item.href),
                    mediaType: item.mediaType,
                  ),
              ],
            ),
        ],
        navigation: [
          for (final link in catalog.navigation)
            OpdsNavigationLink(title: link.title, href: url.conceal(link.href)),
        ],
        next: catalog.next == null ? null : url.conceal(catalog.next!),
        search: catalog.search == null
            ? null
            : OpdsSearchLink(
                href: url.conceal(Uri.parse(catalog.search!.href)).toString(),
                description: catalog.search!.description,
              ),
      );
    } catch (error, stackTrace) {
      _logger.severe(
        'OPDS catalog request failed: errorType=${error.runtimeType}.',
        null,
        stackTrace,
      );
      if (credentials?.url != null && error is http.RequestAbortedException) {
        Error.throwWithStackTrace(
          http.RequestAbortedException(endpoint),
          stackTrace,
        );
      }
      if (credentials?.url != null) {
        Error.throwWithStackTrace(
          http.ClientException(
            'Authenticated OPDS request failed (${error.runtimeType})',
            endpoint,
          ),
          stackTrace,
        );
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  OpdsCatalog _parseJsonCatalog(String body, Uri endpoint) {
    final map = jsonDecode(body) as Map<String, Object?>;
    final metadata = map['metadata'] as Map<Object?, Object?>?;
    final groups = ((map['groups'] as List<Object?>?) ?? const [])
        .whereType<Map<String, dynamic>>();
    final publications =
        [
              ...((map['publications'] as List<Object?>?) ?? const []),
              for (final group in groups)
                ...((group['publications'] as List<Object?>?) ?? const []),
            ]
            .whereType<Map<Object?, Object?>>()
            .map((publication) => _jsonPublication(publication, endpoint))
            .toList(growable: false);
    final navigation =
        [
              ...((map['navigation'] as List<Object?>?) ?? const []),
              for (final group in groups)
                ...((group['navigation'] as List<Object?>?) ?? const []),
            ]
            .whereType<Map<Object?, Object?>>()
            .map((link) => _jsonNavigation(link, endpoint))
            .whereType<OpdsNavigationLink>()
            .toList(growable: false);
    final links = ((map['links'] as List<Object?>?) ?? const [])
        .whereType<Map<Object?, Object?>>()
        .toList();
    final search = links
        .where(
          (link) =>
              link['rel'] == 'search' ||
              link['rel'] is List && (link['rel'] as List).contains('search'),
        )
        .firstOrNull;
    final next = links.where((link) => link['rel'] == 'next').firstOrNull;
    return OpdsCatalog(
      title: metadata?['title'] as String? ?? 'OPDS catalog',
      publications: publications,
      navigation: navigation,
      search: search == null
          ? null
          : OpdsSearchLink(
              href: endpoint.resolve(search['href'] as String).toString(),
              description:
                  search['type'] == 'application/opensearchdescription+xml',
            ),
      next: _resolveHref(endpoint, next?['href']),
    );
  }

  OpdsPublication _jsonPublication(
    Map<Object?, Object?> publication,
    Uri endpoint,
  ) {
    final metadata =
        publication['metadata'] as Map<Object?, Object?>? ?? const {};
    final authorValue = metadata['author'];
    final authors = (authorValue is List ? authorValue : [?authorValue])
        .map(
          (author) => switch (author) {
            String value => value,
            Map<Object?, Object?> value => value['name'] as String? ?? '',
            _ => '',
          },
        )
        .where((author) => author.isNotEmpty)
        .toList(growable: false);
    final acquisitions = ((publication['links'] as List<Object?>?) ?? const [])
        .whereType<Map<Object?, Object?>>()
        .where((link) => _isAcquisition(link['rel']))
        .map(
          (link) => _opdsAcquisition(
            endpoint,
            href: link['href'],
            mediaType: link['type'],
          ),
        )
        .whereType<OpdsAcquisition>()
        .toList(growable: false);
    return OpdsPublication(
      title: metadata['title'] as String? ?? 'Untitled',
      authors: authors,
      acquisitions: acquisitions,
      description: _nonEmptyString(metadata['description']),
      coverUri:
          _coverFromJsonImages(publication['images'], endpoint) ??
          _coverFromJsonLinks(publication['links'], endpoint),
      publishedAt: _dateValue(metadata['published']),
      tags: _jsonTags(metadata['subject']),
    );
  }

  OpdsNavigationLink? _jsonNavigation(
    Map<Object?, Object?> link,
    Uri endpoint,
  ) {
    final href = _resolveHref(endpoint, link['href']);
    if (href == null) {
      return null;
    }
    return OpdsNavigationLink(
      title: link['title'] as String? ?? href.toString(),
      href: href,
    );
  }

  OpdsCatalog _parseAtomCatalog(String body, Uri endpoint) {
    final document = XmlDocument.parse(body);
    final publications = <OpdsPublication>[];
    final navigation = document.rootElement
        .findElements('link')
        .where((link) => _isNavigation(link.getAttribute('rel')))
        .map((link) => _atomNavigation(link, endpoint))
        .whereType<OpdsNavigationLink>()
        .toList();
    for (final entry in document.rootElement.findElements('entry')) {
      final publication = _atomPublication(entry, endpoint);
      // 获取条目优先保留为书籍，不能把它的相关目录当作分类入口。
      final link = publication.acquisitions.isEmpty
          ? entry.findElements('link').where(_isAtomNavigationLink).firstOrNull
          : null;
      final href = _resolveHref(endpoint, link?.getAttribute('href'));
      if (href == null) {
        publications.add(publication);
      } else {
        navigation.add(
          OpdsNavigationLink(title: publication.title, href: href),
        );
      }
    }
    final links = document.rootElement.findElements('link').toList();
    final search = links
        .where((link) => link.getAttribute('rel') == 'search')
        .firstOrNull;
    final next = links
        .where((link) => link.getAttribute('rel') == 'next')
        .firstOrNull;
    return OpdsCatalog(
      title: _elementText(document.rootElement, 'title') ?? 'OPDS catalog',
      publications: publications,
      navigation: navigation,
      search: search?.getAttribute('href') == null
          ? null
          : OpdsSearchLink(
              href: endpoint.resolve(search!.getAttribute('href')!).toString(),
              description:
                  search.getAttribute('type') ==
                  'application/opensearchdescription+xml',
            ),
      next: _resolveHref(endpoint, next?.getAttribute('href')),
    );
  }

  OpdsPublication _atomPublication(XmlElement entry, Uri endpoint) {
    final authors = entry
        .findElements('author')
        .map((author) => _elementText(author, 'name') ?? '')
        .where((author) => author.isNotEmpty)
        .toList(growable: false);
    final acquisitions = entry
        .findElements('link')
        .where((link) => _isAcquisition(link.getAttribute('rel')))
        .map(
          (link) => _opdsAcquisition(
            endpoint,
            href: link.getAttribute('href'),
            mediaType: link.getAttribute('type'),
          ),
        )
        .whereType<OpdsAcquisition>()
        .toList(growable: false);
    return OpdsPublication(
      title: _elementText(entry, 'title') ?? 'Untitled',
      authors: authors,
      acquisitions: acquisitions,
      description:
          _elementText(entry, 'summary') ?? _elementText(entry, 'content'),
      coverUri: _coverFromAtomLinks(entry, endpoint),
      publishedAt: _dateValue(
        _elementText(entry, 'published') ??
            _elementText(entry, 'date') ??
            _elementText(entry, 'issued'),
      ),
      tags: entry
          .findAllElements('subject')
          .map((subject) => subject.innerText.trim())
          .where((subject) => subject.isNotEmpty)
          .toList(growable: false),
    );
  }

  bool _isAtomNavigationLink(XmlElement link) {
    if ((link.getAttribute('href') ?? '').isEmpty) return false;
    final type = link.getAttribute('type');
    if (type == null) return _isNavigation(link.getAttribute('rel'));
    try {
      final mediaType = HeaderValue.parse(type);
      return mediaType.value.toLowerCase() == 'application/atom+xml' &&
          mediaType.parameters['type']?.toLowerCase() != 'entry';
    } on FormatException {
      return false;
    } on HttpException {
      return false;
    }
  }

  Uri? _coverFromJsonLinks(Object? value, Uri endpoint) {
    final links = (value as List<Object?>?) ?? const [];
    for (final link in links.whereType<Map<Object?, Object?>>()) {
      final rel = link['rel'];
      if (rel is String && (rel == 'cover' || rel == 'thumbnail')) {
        final cover = _resolveHref(endpoint, link['href']);
        if (cover != null) {
          return cover;
        }
      }
    }
    return null;
  }

  Uri? _coverFromJsonImages(Object? value, Uri endpoint) {
    if (value is! List) return null;
    for (final image in value.whereType<Map<Object?, Object?>>()) {
      final uri = _resolveHref(endpoint, image['href']);
      if (uri != null) return uri;
    }
    return null;
  }

  Uri? _coverFromAtomLinks(XmlElement entry, Uri endpoint) {
    for (final link in entry.findElements('link')) {
      final rel = link.getAttribute('rel');
      if (rel == 'http://opds-spec.org/image' ||
          rel == 'http://opds-spec.org/image/thumbnail') {
        final cover = _resolveHref(endpoint, link.getAttribute('href'));
        if (cover != null) {
          return cover;
        }
      }
    }
    return null;
  }

  OpdsNavigationLink? _atomNavigation(XmlElement link, Uri endpoint) {
    final href = _resolveHref(endpoint, link.getAttribute('href'));
    if (href == null) {
      return null;
    }
    return OpdsNavigationLink(
      title: link.getAttribute('title') ?? href.toString(),
      href: href,
    );
  }

  String? _elementText(XmlElement element, String localName) {
    for (final child in element.childElements) {
      if (child.name.local == localName) {
        return child.innerText.trim();
      }
    }
    return null;
  }

  String? _nonEmptyString(Object? value) {
    if (value is! String) {
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  DateTime? _dateValue(Object? value) {
    final text = _nonEmptyString(value);
    return text == null ? null : DateTime.tryParse(text);
  }

  List<String> _jsonTags(Object? value) => switch (value) {
    String tag when tag.trim().isNotEmpty => [tag.trim()],
    List<Object?> values =>
      values
          .map(
            (tag) => switch (tag) {
              String value => value.trim(),
              Map<Object?, Object?> value =>
                (value['name'] as String? ?? '').trim(),
              _ => '',
            },
          )
          .where((tag) => tag.isNotEmpty)
          .toList(growable: false),
    _ => const [],
  };

  bool _isAcquisition(Object? rel) {
    if (rel is List) return rel.any(_isAcquisition);
    return rel is String && (rel.contains('acquisition') || rel == 'download');
  }

  bool _isNavigation(String? rel) {
    return rel == 'subsection' || rel == 'navigation';
  }

  Uri? _resolveHref(Uri endpoint, Object? href) {
    return href is String && href.isNotEmpty ? endpoint.resolve(href) : null;
  }

  OpdsAcquisition? _opdsAcquisition(
    Uri endpoint, {
    required Object? href,
    required Object? mediaType,
  }) {
    final resolvedHref = _resolveHref(endpoint, href);
    return resolvedHref == null
        ? null
        : OpdsAcquisition(
            href: resolvedHref,
            mediaType: mediaType is String ? mediaType : null,
          );
  }
}

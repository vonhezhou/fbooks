import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/epub_cfi.dart';
import 'package:fbooks/domain/reading/epub_cfi_mapping.dart';
import 'package:xml/xml.dart';

const _xhtml = 'http://www.w3.org/1999/xhtml';

Never _fail(EpubCfiMappingReason reason) =>
    throw EpubCfiMappingException(reason);

class EpubCfiXmlPoint {
  const EpubCfiXmlPoint(this.chunk, this.offset);
  final EpubCfiXmlChunk chunk;
  final int offset;
  int get globalOffset => chunk.globalStart + offset;
}

class EpubCfiXmlChunk {
  EpubCfiXmlChunk({
    required this.parent,
    required this.index,
    required this.text,
    required this.globalStart,
  });
  final XmlElement parent;
  final int index;
  final String text;
  final int globalStart;
}

/// 原始 XML infoset 的 CFI 节点索引，注释与 PI 不占步骤，CDATA 与文本合并。
class EpubCfiXmlDocument {
  EpubCfiXmlDocument(String markup) {
    final entities = RegExp(
      r'<!\[CDATA\[[\s\S]*?\]\]>|<!--[\s\S]*?-->|<\?[\s\S]*?\?>|<!ENTITY\b|&([A-Za-z_:][A-Za-z0-9_.:-]*);',
    );
    for (final token in entities.allMatches(markup)) {
      if (token[0]!.startsWith('<!ENTITY') ||
          (token[1] != null &&
              !{'amp', 'lt', 'gt', 'apos', 'quot'}.contains(token[1]))) {
        _fail(EpubCfiMappingReason.unsupportedFeature);
      }
    }
    try {
      document = XmlDocument.parse(
        markup.replaceAll('\r\n', '\n').replaceAll('\r', '\n'),
      );
    } catch (_) {
      _fail(EpubCfiMappingReason.invalidSource);
    }
    final text = StringBuffer();
    var elements = 0;
    void index(XmlElement element, List<EpubCfiStep> path) {
      if (path.length > 253 || ++elements > 100000) {
        _fail(EpubCfiMappingReason.budgetExceeded);
      }
      _paths[element] = path;
      _starts[element] = text.length;
      for (final id in _ids(element)) {
        _idOwners.putIfAbsent(id, () => <XmlElement>{}).add(element);
      }
      final chunks = <EpubCfiXmlChunk>[];
      final pending = StringBuffer();
      var childNumber = 0;
      void flush() {
        final value = pending.toString();
        chunks.add(
          EpubCfiXmlChunk(
            parent: element,
            index: childNumber * 2 + 1,
            text: value,
            globalStart: text.length,
          ),
        );
        text.write(value);
        pending.clear();
      }

      for (final node in element.children) {
        if (node is XmlText || node is XmlCDATA) {
          pending.write(node.value);
        } else if (node is XmlElement) {
          flush();
          childNumber++;
          final ids = _ids(node);
          index(node, [
            ...path,
            EpubCfiStep(
              childNumber * 2,
              assertion: ids.isEmpty
                  ? null
                  : EpubCfiAssertion(values: [ids.first]),
            ),
          ]);
        }
      }
      flush();
      _chunks[element] = chunks;
      _ends[element] = text.length;
    }

    index(document.rootElement, []);
    rawText = text.toString();
  }

  late final XmlDocument document;
  late final String rawText;
  final _paths = <XmlElement, List<EpubCfiStep>>{};
  final _chunks = <XmlElement, List<EpubCfiXmlChunk>>{};
  final _idOwners = <String, Set<XmlElement>>{};
  final _starts = <XmlElement, int>{};
  final _ends = <XmlElement, int>{};

  List<String> _ids(XmlElement element) => [
    for (final attribute in element.attributes)
      if (attribute.name.local == 'id' &&
          (attribute.name.prefix == null ||
              (attribute.name.prefix == 'xml' &&
                  attribute.name.namespaceUri == null) ||
              attribute.name.namespaceUri ==
                  'http://www.w3.org/XML/1998/namespace') &&
          attribute.value.isNotEmpty)
        attribute.value,
  ];

  List<EpubCfiStep> pathTo(XmlElement element) {
    final result = _paths[element];
    if (result == null) _fail(EpubCfiMappingReason.invalidLocation);
    for (final step in result) {
      final id = step.assertion?.values.single;
      if (id != null && _idOwners[id]!.length != 1) {
        _fail(EpubCfiMappingReason.ambiguous);
      }
    }
    return result;
  }

  void _verify(XmlElement element, EpubCfiAssertion? assertion) {
    if (assertion == null) return;
    if (assertion.parameters.isNotEmpty || assertion.values.length != 1) {
      _fail(EpubCfiMappingReason.unsupportedFeature);
    }
    final id = assertion.values.single;
    if (!_ids(element).contains(id)) {
      _fail(EpubCfiMappingReason.assertionMismatch);
    }
    if (_idOwners[id]?.length != 1) _fail(EpubCfiMappingReason.ambiguous);
  }

  XmlElement element(List<EpubCfiStep> steps) {
    var current = document.rootElement;
    for (final step in steps) {
      if (step.index < 2 || step.index.isOdd) {
        _fail(EpubCfiMappingReason.invalidLocation);
      }
      final children = current.childElements.toList();
      final index = step.index ~/ 2 - 1;
      if (index >= children.length) _fail(EpubCfiMappingReason.invalidLocation);
      current = children[index];
      _verify(current, step.assertion);
    }
    return current;
  }

  EpubCfiXmlPoint point(EpubCfiSegment segment) {
    if (segment.steps.isEmpty || !segment.steps.last.isText) {
      _fail(EpubCfiMappingReason.nonLossless);
    }
    final parent = element(
      segment.steps.take(segment.steps.length - 1).toList(),
    );
    final step = segment.steps.last;
    if (step.assertion != null) _fail(EpubCfiMappingReason.unsupportedFeature);
    final chunks = _chunks[parent]!;
    final index = (step.index - 1) ~/ 2;
    if (index < 0 || index >= chunks.length) {
      _fail(EpubCfiMappingReason.invalidLocation);
    }
    final chunk = chunks[index];
    final offset = segment.offset ?? 0;
    if (offset > chunk.text.length) _fail(EpubCfiMappingReason.invalidLocation);
    if (!cfiTextBoundary(chunk.text, offset)) {
      _fail(EpubCfiMappingReason.nonLossless);
    }
    final point = EpubCfiXmlPoint(chunk, offset);
    final assertion = segment.assertion;
    if (assertion != null) {
      if (assertion.parameters.isNotEmpty) {
        _fail(EpubCfiMappingReason.unsupportedFeature);
      }
      final values = assertion.values;
      final before = values.isEmpty ? '' : values.first;
      final after = values.length < 2 ? '' : values[1];
      if (!_collapse(rawText.substring(0, point.globalOffset))
              .endsWith(before) ||
          !_collapse(rawText.substring(point.globalOffset)).startsWith(after)) {
        _fail(EpubCfiMappingReason.assertionMismatch);
      }
    }
    return point;
  }

  EpubCfiSegment segment(EpubCfiXmlPoint point) {
    final at = point.globalOffset;
    var from = (at - 12).clamp(0, rawText.length);
    var to = (at + 12).clamp(0, rawText.length);
    if (!cfiTextBoundary(rawText, from)) from++;
    if (!cfiTextBoundary(rawText, to)) to--;
    final before = _collapse(rawText.substring(from, at));
    final after = _collapse(rawText.substring(at, to));
    return EpubCfiSegment(
      steps: [...pathTo(point.chunk.parent), EpubCfiStep(point.chunk.index)],
      offset: point.offset,
      assertion: before.isEmpty && after.isEmpty
          ? null
          : EpubCfiAssertion(
              values: after.isEmpty ? [before] : [before, after],
            ),
    );
  }

  EpubCfiXmlProjection projectBody() {
    final root = document.rootElement;
    if (root.name.local != 'html' || root.name.namespaceUri != _xhtml) {
      _fail(EpubCfiMappingReason.unsupportedFeature);
    }
    final bodies = root.childElements
        .where((e) => e.name.local == 'body' && e.name.namespaceUri == _xhtml)
        .toList();
    if (bodies.length != 1) _fail(EpubCfiMappingReason.invalidSource);
    final body = bodies.single;
    final heading = root.descendants
        .whereType<XmlElement>()
        .where((e) => ['h1', 'h2', 'h3'].contains(e.name.local))
        .firstOrNull;
    final removedHeading =
        heading != null &&
            !heading.descendants.whereType<XmlElement>().any(
              (e) => e.name.local == 'math',
            )
        ? heading
        : null;
    const ignored = {
      'script',
      'style',
      'svg',
      'math',
      'img',
      'object',
      'iframe',
      'embed',
      'audio',
      'video',
      'canvas',
    };
    final visible = <_ProjectedChunk>[];
    final excluded = <(int, int)>[];
    final canonical = StringBuffer();
    void visit(XmlElement element) {
      if (identical(element, removedHeading) ||
          ignored.contains(element.name.local)) {
        excluded.add((_starts[element]!, _ends[element]!));
        return;
      }
      final chunks = _chunks[element]!;
      final children = element.childElements.toList();
      for (var i = 0; i < chunks.length; i++) {
        final chunk = chunks[i];
        final indices = <int>[];
        final text = StringBuffer();
        for (var j = 0; j < chunk.text.length; j++) {
          final unit = chunk.text.substring(j, j + 1);
          if (FlowTextIndex.normalize(unit).isNotEmpty) {
            indices.add(j);
            text.write(unit);
          }
        }
        if (indices.isNotEmpty) {
          visible.add(
            _ProjectedChunk(
              chunk,
              canonical.length,
              Uint32List.fromList(indices),
            ),
          );
          canonical.write(text);
        }
        if (i < children.length) visit(children[i]);
      }
    }

    visit(body);
    return EpubCfiXmlProjection(this, canonical.toString(), visible, excluded);
  }
}

class _ProjectedChunk {
  const _ProjectedChunk(this.raw, this.start, this.indices);
  final EpubCfiXmlChunk raw;
  final int start;
  final Uint32List indices;
  int get end => start + indices.length;
}

class EpubCfiXmlProjection {
  EpubCfiXmlProjection(this.document, this.text, this._chunks, this._excluded);
  final EpubCfiXmlDocument document;
  final String text;
  final List<_ProjectedChunk> _chunks;
  final List<(int, int)> _excluded;

  EpubCfiXmlPoint point(int offset, {bool end = false}) {
    if (offset < 0 ||
        offset > text.length ||
        _chunks.isEmpty ||
        !cfiTextBoundary(text, offset)) {
      _fail(EpubCfiMappingReason.nonLossless);
    }
    if (offset == text.length) {
      final last = _chunks.last;
      return EpubCfiXmlPoint(last.raw, last.indices.last + 1);
    }
    if (end && offset > 0) {
      final chunk = _chunks.lastWhere((c) => c.start < offset);
      return EpubCfiXmlPoint(
        chunk.raw,
        chunk.indices[offset - chunk.start - 1] + 1,
      );
    }
    final chunk = _chunks.firstWhere((c) => offset < c.end);
    return EpubCfiXmlPoint(chunk.raw, chunk.indices[offset - chunk.start]);
  }

  int offset(EpubCfiXmlPoint point, {bool end = false}) {
    final matches = _chunks
        .where((c) => identical(c.raw, point.chunk))
        .toList();
    if (matches.length != 1) _fail(EpubCfiMappingReason.nonLossless);
    final chunk = matches.single;
    final wanted = end ? point.offset - 1 : point.offset;
    var low = 0;
    var high = chunk.indices.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (chunk.indices[mid] < wanted) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    if (low < chunk.indices.length && chunk.indices[low] == wanted) {
      return chunk.start + low + (end ? 1 : 0);
    }
    if (!end &&
        identical(chunk, _chunks.last) &&
        point.offset == chunk.indices.last + 1) {
      return text.length;
    }
    _fail(EpubCfiMappingReason.nonLossless);
  }

  String quote(EpubCfiXmlPoint start, EpubCfiXmlPoint end) {
    final from = start.globalOffset;
    final to = end.globalOffset;
    if (from > to) _fail(EpubCfiMappingReason.invalidLocation);
    if (_excluded.any(
      (r) => r.$1 == r.$2 ? from < r.$1 && r.$1 < to : from < r.$2 && to > r.$1,
    )) {
      _fail(EpubCfiMappingReason.nonLossless);
    }
    return document.rawText.substring(from, to);
  }
}

String _collapse(String value) => value.replaceAll(RegExp(r'[ \t\r\n]+'), ' ');

bool cfiTextBoundary(String text, int offset) =>
    offset >= 0 &&
    offset <= text.length &&
    (offset == 0 ||
        offset == text.length ||
        !(text.codeUnitAt(offset - 1) >= 0xd800 &&
            text.codeUnitAt(offset - 1) <= 0xdbff &&
            text.codeUnitAt(offset) >= 0xdc00 &&
            text.codeUnitAt(offset) <= 0xdfff));

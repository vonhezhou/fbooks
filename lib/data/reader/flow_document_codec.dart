import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/flow_formula.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_box_margin.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_background_image.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/flow_text_decoration_line.dart';

/// 独立章节的正文编码与按摘要命名的外置资源。
///
/// 资源不包含在 [chapterBytes] 中；调用方须全部写入暂存快照后再原子发布。
class FlowChapterParts {
  const FlowChapterParts({required this.chapterBytes, required this.resources});

  final Uint8List chapterBytes;
  final Map<String, Uint8List> resources;
}

// 内部产物使用固定类型与字段白名单；v2 共享不可变样式，仍可读取 v1。
class FlowDocumentCodec {
  static const version = 2;
  static const maxFileBytes = 256 * 1024 * 1024;
  static const maxResourceBytes = 128 * 1024 * 1024;
  static const maxResources = 4096;
  static const maxDepth = 512;
  static const maxNodes = 1000000;

  Uint8List encode(FlowDocument document) => _encode(document);

  /// 独立编码章节，保留原索引和身份，不伪装成从零编号的整本书。
  Uint8List encodeChapter(FlowChapter chapter) {
    _chapterIdentity(chapter);
    return _encode(chapter);
  }

  /// 将资源与正文拆开编码，供仓储跨章按摘要去重。
  ///
  /// 使用独立的外置资源封装 v1，不改变原整书／自包含章节编码 v2。
  FlowChapterParts encodeChapterParts(FlowChapter chapter) {
    _chapterIdentity(chapter);
    final writer = _DocumentWriter();
    final content = writer.pack(chapter);
    final source = jsonEncode({
      'storageVersion': 1,
      'documentVersion': version,
      'resources': writer.resources.keys.toList(),
      'styles': writer.styles,
      'chapter': content,
    });
    validateJsonNesting(source);
    final bytes = Uint8List.fromList(utf8.encode(source));
    if (bytes.length > maxFileBytes) {
      throw const FormatException('Internal chapter file budget exceeded');
    }
    return FlowChapterParts(
      chapterBytes: bytes.asUnmodifiableView(),
      resources: Map.unmodifiable(
        writer.resources.map(
          (key, value) =>
              MapEntry(key, Uint8List.fromList(value).asUnmodifiableView()),
        ),
      ),
    );
  }

  /// 逐项读取外置资源并验证预算与摘要，再解码章节。
  ///
  /// [readResource] 必须执行有界读取，第二个参数为剩余资源字节预算。
  /// 文件缺失或 I/O 错误原样上抛，不回退到其他快照或网络资源。
  Future<FlowChapter> decodeChapterParts(
    Uint8List bytes, {
    required Future<Uint8List> Function(String digest, int maxBytes)
    readResource,
  }) async {
    if (bytes.length > maxFileBytes) {
      throw const FormatException('Internal chapter file budget exceeded');
    }
    try {
      final source = utf8.decode(bytes);
      validateJsonNesting(source);
      final root = jsonDecode(source) as Map<String, dynamic>;
      _keys(root, {
        'storageVersion',
        'documentVersion',
        'resources',
        'styles',
        'chapter',
      });
      if (root['storageVersion'] != 1 || root['documentVersion'] != version) {
        throw const FormatException('Unsupported external chapter version');
      }
      final hashes = (root['resources'] as List).cast<String>();
      final digestPattern = RegExp(r'^[a-f0-9]{64}$');
      if (hashes.length > maxResources ||
          hashes.toSet().length != hashes.length ||
          hashes.any((hash) => !digestPattern.hasMatch(hash))) {
        throw const FormatException('Invalid external resource list');
      }
      final resources = <String, Uint8List>{};
      var total = 0;
      for (final hash in hashes) {
        final content = await readResource(hash, maxResourceBytes - total);
        total += content.length;
        if (total > maxResourceBytes ||
            sha256.convert(content).toString() != hash) {
          throw const FormatException('Invalid external resource');
        }
        resources[hash] = content;
      }
      final value = _unpack(
        root['chapter'],
        root['styles'],
        resources,
        allowStyles: true,
      );
      if (value is! FlowChapter) {
        throw const FormatException('Expected external chapter');
      }
      _chapterIdentity(value);
      return value;
    } on FormatException {
      rethrow;
    } on TypeError {
      throw const FormatException('Invalid external chapter');
    } on ArgumentError {
      throw const FormatException('Invalid external chapter');
    } on AssertionError {
      throw const FormatException('Invalid external chapter');
    }
  }

  Uint8List _encode(Object value) {
    final writer = _DocumentWriter();
    final content = writer.pack(value);
    final source = jsonEncode({
      'version': version,
      'resources': writer.resources.map(
        (key, bytes) => MapEntry(key, base64Encode(bytes)),
      ),
      'styles': writer.styles,
      'document': content,
    });
    // 逻辑值深度与 JSON 包装深度分别校验，避免编码出自身无法读取的产物。
    validateJsonNesting(source);
    final bytes = Uint8List.fromList(utf8.encode(source));
    if (bytes.length > maxFileBytes) {
      throw const FormatException('Internal document file budget exceeded');
    }
    return bytes;
  }

  FlowDocument decode(Uint8List bytes) {
    final value = _decode(bytes);
    if (value is! FlowDocument) {
      throw const FormatException('Expected internal document');
    }
    return value;
  }

  FlowChapter decodeChapter(Uint8List bytes) {
    final value = _decode(bytes);
    if (value is! FlowChapter) {
      throw const FormatException('Expected internal chapter');
    }
    _chapterIdentity(value);
    return value;
  }

  static void _chapterIdentity(FlowChapter chapter) {
    if (chapter.index < 0 || chapter.sourceKey?.isNotEmpty != true) {
      throw const FormatException('Invalid internal chapter identity');
    }
  }

  Object? _decode(Uint8List bytes) {
    if (bytes.length > maxFileBytes) {
      throw const FormatException('Internal document file budget exceeded');
    }
    try {
      final source = utf8.decode(bytes);
      validateJsonNesting(source);
      final root = jsonDecode(source) as Map<String, dynamic>;
      final encodedVersion = root['version'];
      if (encodedVersion != 1 && encodedVersion != version) {
        throw const FormatException('Unsupported internal document version');
      }
      _keys(root, {
        'version',
        'resources',
        'document',
        if (encodedVersion == 2) 'styles',
      });
      final rawResources = root['resources'] as Map<String, dynamic>;
      if (rawResources.length > maxResources) {
        throw const FormatException('Internal resource count exceeded');
      }
      final resources = <String, Uint8List>{};
      var total = 0;
      for (final entry in rawResources.entries) {
        final encoded = entry.value as String;
        if (encoded.length > ((maxResourceBytes - total + 2) ~/ 3) * 4) {
          throw const FormatException('Internal resource budget exceeded');
        }
        final content = base64Decode(encoded);
        total += content.length;
        if (total > maxResourceBytes ||
            sha256.convert(content).toString() != entry.key) {
          throw const FormatException('Invalid internal resource');
        }
        resources[entry.key] = content;
      }
      return _unpack(
        root['document'],
        root['styles'],
        resources,
        allowStyles: encodedVersion == 2,
      );
    } on FormatException {
      rethrow;
    } on TypeError {
      throw const FormatException('Invalid internal document');
    } on ArgumentError {
      throw const FormatException('Invalid internal document');
    } on AssertionError {
      throw const FormatException('Invalid internal document');
    }
  }

  Object? _unpack(
    Object? content,
    Object? rawStyles,
    Map<String, Uint8List> resources, {
    required bool allowStyles,
  }) {
    final reader = _DocumentReader(resources, allowStyles: allowStyles);
    if (allowStyles) {
      final styles = rawStyles as List;
      if (styles.length > maxNodes) {
        throw const FormatException('Internal document complexity exceeded');
      }
      reader.nodes = 1;
      for (final entry in styles) {
        final style = reader.unpack(entry);
        if (!_isSharedStyle(style)) {
          throw const FormatException('Invalid shared style');
        }
        reader.styles.add(style!);
      }
    }
    return reader.unpack(content);
  }

  static void validateJsonNesting(String source) {
    var quoted = false;
    var escaped = false;
    var depth = 0;
    for (final char in source.codeUnits) {
      if (quoted) {
        if (escaped) {
          escaped = false;
        } else if (char == 0x5c) {
          escaped = true;
        } else if (char == 0x22) {
          quoted = false;
        }
      } else if (char == 0x22) {
        quoted = true;
      } else if (char == 0x7b || char == 0x5b) {
        if (++depth > maxDepth) {
          throw const FormatException('Internal document nesting exceeded');
        }
      } else if (char == 0x7d || char == 0x5d) {
        depth--;
      }
    }
  }
}

class _DocumentWriter {
  final resources = <String, Uint8List>{};
  var resourceBytes = 0;
  var nodes = 1; // 与 v2 读取端一样计入样式表容器。
  final styles = <Object?>[];
  final _styleIndices = <String, int>{};

  Object? pack(Object? value, [int depth = 0]) {
    if (++nodes > FlowDocumentCodec.maxNodes ||
        depth > FlowDocumentCodec.maxDepth) {
      throw const FormatException('Internal document complexity exceeded');
    }
    if (_isSharedStyle(value)) {
      final key = jsonEncode(_styleKey(value));
      final existing = _styleIndices[key];
      if (existing != null) return {'t': 'style', 'v': existing};
      // 先发布子样式再发布父样式，读取端只允许引用已经验证的对象。
      if (++nodes > FlowDocumentCodec.maxNodes) {
        throw const FormatException('Internal document complexity exceeded');
      }
      final packed = _packValue(value, 0);
      final index = styles.length;
      styles.add(packed);
      _styleIndices[key] = index;
      return {'t': 'style', 'v': index};
    }
    return _packValue(value, depth);
  }

  Object? _packValue(Object? value, int depth) {
    if (value == null || value is String || value is bool || value is num) {
      if (value is num && !value.isFinite) {
        throw const FormatException('Non-finite internal value');
      }
      return value;
    }
    if (value is Uint8List) {
      final hash = sha256.convert(value).toString();
      if (!resources.containsKey(hash)) {
        resourceBytes += value.length;
        if (resourceBytes > FlowDocumentCodec.maxResourceBytes ||
            resources.length >= FlowDocumentCodec.maxResources) {
          throw const FormatException('Internal resource budget exceeded');
        }
        resources[hash] = value;
      }
      return {'t': 'bytes', 'v': hash};
    }
    if (value is Iterable) {
      return value.map((item) => pack(item, depth + 1)).toList();
    }
    if (value is Map<String, Object?>) {
      return value.map((key, item) => MapEntry(key, pack(item, depth + 1)));
    }
    _validate(value);
    final node = _fields(value);
    final fields = node['v'];
    // 类型标签与包装 Map 不再次计数；与读取端使用相同的逻辑值预算。
    return {
      't': node['t'],
      'v': fields is Map<String, Object?>
          ? {
              for (final entry in fields.entries)
                if (!(_fieldDefaults[node['t']]?.containsKey(entry.key) ??
                        false) ||
                    entry.value != _fieldDefaults[node['t']]![entry.key])
                  entry.key: pack(entry.value, depth + 1),
            }
          : fields,
    };
  }

  Object? _styleKey(Object? value, [int depth = 0]) {
    if (depth > FlowDocumentCodec.maxDepth) {
      throw const FormatException('Internal document complexity exceeded');
    }
    if (value == null || value is String || value is bool || value is num) {
      if (value is num && !value.isFinite) {
        throw const FormatException('Non-finite internal value');
      }
      return value;
    }
    if (value is Map<String, Object?>) {
      return value.map(
        (key, item) => MapEntry(key, _styleKey(item, depth + 1)),
      );
    }
    _validate(value);
    return _styleKey(_fields(value), depth + 1);
  }

  Map<String, Object?> _fields(Object value) => switch (value) {
    FlowDocument value => {
      't': 'FlowDocument',
      'v': {
        'publicationId': value.publicationId,
        'pageDirection': value.pageDirection,
        'chapters': value.chapters,
        'tableOfContents': value.tableOfContents,
      },
    },
    FlowTableOfContentsEntry value => {
      't': 'FlowTableOfContentsEntry',
      'v': {
        'title': value.title,
        'chapterIndex': value.chapterIndex,
        'anchor': value.anchor,
      },
    },
    FlowChapter value => {
      't': 'FlowChapter',
      'v': {
        'index': value.index,
        'title': value.title,
        'text': value.text,
        'sourceKey': value.sourceKey,
        'embeddedFonts': value.embeddedFonts,
        'blocks': value.blocks,
        'layoutFeatures': value.layoutFeatures,
        'inlines': value.inlines,
        'estimatedCharacterCount': value.estimatedCharacterCount,
      },
    },
    FlowInline value => {
      't': 'FlowInline',
      'v': {
        'text': value.text,
        'emphasized': value.emphasized,
        'linkTargetChapterIndex': value.linkTargetChapterIndex,
        'imageBytes': value.imageBytes,
        'imageMimeType': value.imageMimeType,
        'table': value.table,
        'strong': value.strong,
        'fontWeight': value.fontWeight,
        'fontStyle': value.fontStyle,
        'underlined': value.underlined,
        'struckThrough': value.struckThrough,
        'decorationLines': value.decorationLines,
        'monospace': value.monospace,
        'script': value.script,
        'fontFamily': value.fontFamily,
        'fontFamilies': value.fontFamilies,
        'linkTarget': value.linkTarget,
        'formula': value.formula,
      },
    },
    FlowListMarkerText value => {
      't': 'FlowListMarkerText',
      'v': {'text': value.text},
    },
    FlowListMarkerRaster value => {
      't': 'FlowListMarkerRaster',
      'v': {'bytes': value.bytes},
    },
    FlowListMarkerImage value => {
      't': 'FlowListMarkerImage',
      'v': {'bytes': value.bytes, 'inside': value.inside},
    },
    FlowTableCellStyle value => {
      't': 'FlowTableCellStyle',
      'v': {
        'padding': value.padding,
        'decoration': value.decoration,
        'background': value.background,
        'alignment': value.alignment,
        'rightToLeft': value.rightToLeft,
        'verticalAlignment': value.verticalAlignment,
        'hideEmptyDecoration': value.hideEmptyDecoration,
        'minimumHeight': value.minimumHeight,
        'minimumWidth': value.minimumWidth,
      },
    },
    FlowTableSpacing value => {
      't': 'FlowTableSpacing',
      'v': {'horizontal': value.horizontal, 'vertical': value.vertical},
    },
    FlowTableCellSpan value => {
      't': 'FlowTableCellSpan',
      'v': {'columnSpan': value.columnSpan, 'rowSpan': value.rowSpan},
    },
    FlowTableRowLayout value => {
      't': 'FlowTableRowLayout',
      'v': {
        'group': value.group,
        'sourceIndex': value.sourceIndex,
        'cells': value.cells,
        'decoration': value.decoration,
        'minimumHeight': value.minimumHeight,
      },
    },
    FlowTableTrackLayout value => {
      't': 'FlowTableTrackLayout',
      'v': {
        'start': value.start,
        'span': value.span,
        'decoration': value.decoration,
        'minimumWidth': value.minimumWidth,
      },
    },
    FlowTable value => {
      't': 'FlowTable',
      'v': {
        'rows': value.rows,
        'cellInlines': value.cellInlines,
        'cellStyles': value.cellStyles,
        'rightToLeft': value.rightToLeft,
        'spacing': value.spacing,
        'rowLayout': value.rowLayout,
        'collapsedBorders': value.collapsedBorders,
        'decoration': value.decoration,
        'declaredColumns': value.declaredColumns,
        'columnLayout': value.columnLayout,
        'columnGroups': value.columnGroups,
        'rowGroups': value.rowGroups,
        'background': value.background,
      },
    },
    FlowEmbeddedFont value => {
      't': 'FlowEmbeddedFont',
      'v': {'family': value.family, 'faces': value.faces},
    },
    FlowLinkTarget value => {
      't': 'FlowLinkTarget',
      'v': {
        'chapterIndex': value.chapterIndex,
        'anchor': value.anchor,
        'isFootnote': value.isFootnote,
      },
    },
    FlowFootnoteLink value => {
      't': 'FlowFootnoteLink',
      'v': {'label': value.label, 'target': value.target},
    },
    FlowFootnote value => {
      't': 'FlowFootnote',
      'v': {'text': value.text, 'links': value.links},
    },
    FlowFormula value => {
      't': 'FlowFormula',
      'v': {
        'tex': value.tex,
        'alternativeText': value.alternativeText,
        'displayStyle': value.displayStyle,
      },
    },
    FlowLength value => {
      't': 'FlowLength',
      'v': {'value': value.value, 'unit': value.unit},
    },
    FlowBoxInsets value => {
      't': 'FlowBoxInsets',
      'v': {
        'top': value.top,
        'right': value.right,
        'bottom': value.bottom,
        'left': value.left,
      },
    },
    FlowDirectionalBoxInsets value => {
      't': 'FlowDirectionalBoxInsets',
      'v': {'leftToRight': value.leftToRight, 'rightToLeft': value.rightToLeft},
    },
    FlowBoxMargin value => {
      't': 'FlowBoxMargin',
      'v': {
        'top': value.top,
        'right': value.right,
        'bottom': value.bottom,
        'left': value.left,
      },
    },
    FlowDirectionalBoxMargin value => {
      't': 'FlowDirectionalBoxMargin',
      'v': {'leftToRight': value.leftToRight, 'rightToLeft': value.rightToLeft},
    },
    FlowBoxColor value => {
      't': 'FlowBoxColor',
      'v': {'argb': value.argb},
    },
    FlowBoxBorderSide value => {
      't': 'FlowBoxBorderSide',
      'v': {'width': value.width, 'color': value.color, 'style': value.style},
    },
    FlowBoxDecoration value => {
      't': 'FlowBoxDecoration',
      'v': {
        'backgroundColor': value.backgroundColor,
        'top': value.top,
        'right': value.right,
        'bottom': value.bottom,
        'left': value.left,
      },
    },
    FlowDirectionalBoxDecoration value => {
      't': 'FlowDirectionalBoxDecoration',
      'v': {'leftToRight': value.leftToRight, 'rightToLeft': value.rightToLeft},
    },
    FlowBackgroundImage value => {
      't': 'FlowBackgroundImage',
      'v': {
        'bytes': value.bytes,
        'fit': value.fit,
        'repeat': value.repeat,
        'x': value.x,
        'y': value.y,
      },
    },
    FlowBlock value
        when !const {
          FlowBlockKind.image,
          FlowBlockKind.table,
          FlowBlockKind.formula,
          FlowBlockKind.divider,
          FlowBlockKind.group,
        }.contains(value.kind) =>
      {
        't': 'FlowBlock.text',
        'v': {
          'inlines': value.inlines,
          'kind': value.kind,
          'headingLevel': value.headingLevel,
          'depth': value.depth,
          'marker': value.marker,
          'markerSeparator': value.markerSeparator,
          'markerMode': value.markerMode,
          'markerOutside': value.markerOutside,
          'markerImage': value.markerImage,
          'markerParts': value.markerParts,
          'alignment': value.alignment,
          'rightToLeft': value.rightToLeft,
          'boxKind': value.boxKind,
          'fontWeight': value.fontWeight,
          'fontStyle': value.fontStyle,
          'fontFamilies': value.fontFamilies,
        },
      },
    FlowBlock value when value.kind == FlowBlockKind.image => {
      't': 'FlowBlock.image',
      'v': {
        'imageBytes': value.imageBytes,
        'alternativeText': value.alternativeText,
        'imageMediaType': value.imageMediaType,
        'imageWidth': value.imageWidth,
        'imageHeight': value.imageHeight,
      },
    },
    FlowBlock value when value.kind == FlowBlockKind.table => {
      't': 'FlowBlock.table',
      'v': {'table': value.table},
    },
    FlowBlock value when value.kind == FlowBlockKind.divider => {
      't': 'FlowBlock.divider',
      'v': <String, Object?>{},
    },
    FlowBlock value when value.kind == FlowBlockKind.formula => {
      't': 'FlowBlock.formula',
      'v': {'formula': value.formula},
    },
    FlowBlock value when value.kind == FlowBlockKind.group => {
      't': 'FlowBlock.group',
      'v': {
        'children': value.children,
        'background': value.background,
        'padding': value.padding,
        'margin': value.margin,
        'boxKind': value.boxKind,
        'isListContainer': value.isListContainer,
        'decoration': value.decoration,
      },
    },
    FlowInlineScript value => {'t': 'FlowInlineScript', 'v': value.name},
    FlowFontStyle value => {'t': 'FlowFontStyle', 'v': value.name},
    FlowBlockKind value => {'t': 'FlowBlockKind', 'v': value.name},
    FlowBlockAlignment value => {'t': 'FlowBlockAlignment', 'v': value.name},
    FlowListMarkerMode value => {'t': 'FlowListMarkerMode', 'v': value.name},
    FlowTableCellVerticalAlignment value => {
      't': 'FlowTableCellVerticalAlignment',
      'v': value.name,
    },
    FlowLengthUnit value => {'t': 'FlowLengthUnit', 'v': value.name},
    FlowBoxBorderStyle value => {'t': 'FlowBoxBorderStyle', 'v': value.name},
    FlowBackgroundFit value => {'t': 'FlowBackgroundFit', 'v': value.name},
    FlowBackgroundRepeat value => {
      't': 'FlowBackgroundRepeat',
      'v': value.name,
    },
    FlowReadingDirection value => {
      't': 'FlowReadingDirection',
      'v': value.name,
    },
    FlowLayoutFeature value => {'t': 'FlowLayoutFeature', 'v': value.name},
    FlowTextDecorationLine value => {
      't': 'FlowTextDecorationLine',
      'v': value.name,
    },
    _ => throw FormatException(
      'Unsupported internal document value: ${value.runtimeType}',
    ),
  };
}

class _DocumentReader {
  _DocumentReader(this.resources, {required this.allowStyles});
  final Map<String, Uint8List> resources;
  final bool allowStyles;
  final styles = <Object>[];
  var nodes = 0;

  Object? unpack(Object? value, [int depth = 0]) {
    if (++nodes > FlowDocumentCodec.maxNodes ||
        depth > FlowDocumentCodec.maxDepth) {
      throw const FormatException('Internal document complexity exceeded');
    }
    if (value is List) {
      return value.map((item) => unpack(item, depth + 1)).toList();
    }
    if (value is Map<String, dynamic>) {
      _keys(value, {'t', 'v'});
      final type = value['t'] as String;
      if (type == 'style') {
        final index = value['v'];
        if (!allowStyles ||
            index is! int ||
            index < 0 ||
            index >= styles.length) {
          throw const FormatException('Invalid shared style reference');
        }
        return styles[index];
      }
      if (type == 'bytes') {
        final bytes = resources[value['v']];
        if (bytes == null) {
          throw const FormatException('Missing internal resource');
        }
        return bytes;
      }
      final raw = value['v'];
      if (raw is String) return _enum(type, raw);
      final fields = (raw as Map<String, dynamic>).map(
        (key, item) => MapEntry(key, unpack(item, depth + 1)),
      );
      final result = _construct(type, fields);
      _validate(result);
      return result;
    }
    if (value is num && !value.isFinite) {
      throw const FormatException('Non-finite internal value');
    }
    return value;
  }

  Object _enum(String type, String fields) {
    switch (type) {
      case 'FlowInlineScript':
        return FlowInlineScript.values.byName(fields);
      case 'FlowFontStyle':
        return FlowFontStyle.values.byName(fields);
      case 'FlowBlockKind':
        return FlowBlockKind.values.byName(fields);
      case 'FlowBlockAlignment':
        return FlowBlockAlignment.values.byName(fields);
      case 'FlowListMarkerMode':
        return FlowListMarkerMode.values.byName(fields);
      case 'FlowTableCellVerticalAlignment':
        return FlowTableCellVerticalAlignment.values.byName(fields);
      case 'FlowLengthUnit':
        return FlowLengthUnit.values.byName(fields);
      case 'FlowBoxBorderStyle':
        return FlowBoxBorderStyle.values.byName(fields);
      case 'FlowBackgroundFit':
        return FlowBackgroundFit.values.byName(fields);
      case 'FlowBackgroundRepeat':
        return FlowBackgroundRepeat.values.byName(fields);
      case 'FlowReadingDirection':
        return FlowReadingDirection.values.byName(fields);
      case 'FlowLayoutFeature':
        return FlowLayoutFeature.values.byName(fields);
      case 'FlowTextDecorationLine':
        return FlowTextDecorationLine.values.byName(fields);
      default:
        throw const FormatException('Unknown internal enum');
    }
  }

  Object _construct(String type, Map<String, dynamic> fields) {
    if (allowStyles && _fieldDefaults.containsKey(type)) {
      // 只补协议中明确的默认值；显式空列表／集合仍与 null 保持不同身份。
      fields = {..._fieldDefaults[type]!, ...fields};
    }
    switch (type) {
      case 'FlowDocument':
        _keys(fields, {
          'publicationId',
          'pageDirection',
          'chapters',
          'tableOfContents',
        });
        return FlowDocument(
          publicationId: fields['publicationId'] as String,
          pageDirection: fields['pageDirection'] as FlowReadingDirection,
          chapters: List<FlowChapter>.unmodifiable(
            (fields['chapters'] as List).map((item) => item as FlowChapter),
          ),
          tableOfContents: List<FlowTableOfContentsEntry>.unmodifiable(
            (fields['tableOfContents'] as List).map(
              (item) => item as FlowTableOfContentsEntry,
            ),
          ),
        );
      case 'FlowTableOfContentsEntry':
        _keys(fields, {'title', 'chapterIndex', 'anchor'});
        return FlowTableOfContentsEntry(
          title: fields['title'] as String,
          chapterIndex: fields['chapterIndex'] as int,
          anchor: fields['anchor'] == null ? null : fields['anchor'] as String,
        );
      case 'FlowChapter':
        _keys(fields, {
          'index',
          'title',
          'text',
          'sourceKey',
          'embeddedFonts',
          'blocks',
          'layoutFeatures',
          'inlines',
          'estimatedCharacterCount',
        });
        return FlowChapter(
          index: fields['index'] as int,
          title: fields['title'] as String,
          text: fields['text'] as String,
          sourceKey: fields['sourceKey'] == null
              ? null
              : fields['sourceKey'] as String,
          embeddedFonts: List<FlowEmbeddedFont>.unmodifiable(
            (fields['embeddedFonts'] as List).map(
              (item) => item as FlowEmbeddedFont,
            ),
          ),
          blocks: List<FlowBlock>.unmodifiable(
            (fields['blocks'] as List).map((item) => item as FlowBlock),
          ),
          layoutFeatures: Set<FlowLayoutFeature>.unmodifiable(
            (fields['layoutFeatures'] as List).map(
              (item) => item as FlowLayoutFeature,
            ),
          ),
          inlines: List<FlowInline>.unmodifiable(
            (fields['inlines'] as List).map((item) => item as FlowInline),
          ),
          estimatedCharacterCount: fields['estimatedCharacterCount'] == null
              ? null
              : fields['estimatedCharacterCount'] as int,
        );
      case 'FlowInline':
        _keys(fields, {
          'text',
          'emphasized',
          'linkTargetChapterIndex',
          'imageBytes',
          'imageMimeType',
          'table',
          'strong',
          'fontWeight',
          'fontStyle',
          'underlined',
          'struckThrough',
          'decorationLines',
          'monospace',
          'script',
          'fontFamily',
          'fontFamilies',
          'linkTarget',
          'formula',
        });
        return FlowInline(
          text: fields['text'] as String,
          emphasized: fields['emphasized'] as bool,
          linkTargetChapterIndex: fields['linkTargetChapterIndex'] == null
              ? null
              : fields['linkTargetChapterIndex'] as int,
          imageBytes: fields['imageBytes'] == null
              ? null
              : fields['imageBytes'] as Uint8List,
          imageMimeType: fields['imageMimeType'] == null
              ? null
              : fields['imageMimeType'] as String,
          table: fields['table'] == null ? null : fields['table'] as FlowTable,
          strong: fields['strong'] as bool,
          fontWeight: fields['fontWeight'] == null
              ? null
              : fields['fontWeight'] as int,
          fontStyle: fields['fontStyle'] == null
              ? null
              : fields['fontStyle'] as FlowFontStyle,
          underlined: fields['underlined'] as bool,
          struckThrough: fields['struckThrough'] as bool,
          decorationLines: fields['decorationLines'] == null
              ? null
              : Set<FlowTextDecorationLine>.unmodifiable(
                  (fields['decorationLines'] as List).map(
                    (item) => item as FlowTextDecorationLine,
                  ),
                ),
          monospace: fields['monospace'] as bool,
          script: fields['script'] as FlowInlineScript,
          fontFamily: fields['fontFamily'] == null
              ? null
              : fields['fontFamily'] as String,
          fontFamilies: fields['fontFamilies'] == null
              ? null
              : List<String>.unmodifiable(
                  (fields['fontFamilies'] as List).map(
                    (item) => item as String,
                  ),
                ),
          linkTarget: fields['linkTarget'] == null
              ? null
              : fields['linkTarget'] as FlowLinkTarget,
          formula: fields['formula'] == null
              ? null
              : fields['formula'] as FlowFormula,
        );
      case 'FlowListMarkerText':
        _keys(fields, {'text'});
        return FlowListMarkerText(fields['text'] as String);
      case 'FlowListMarkerRaster':
        _keys(fields, {'bytes'});
        return FlowListMarkerRaster(fields['bytes'] as Uint8List);
      case 'FlowListMarkerImage':
        _keys(fields, {'bytes', 'inside'});
        return FlowListMarkerImage(
          bytes: fields['bytes'] as Uint8List,
          inside: fields['inside'] as bool,
        );
      case 'FlowTableCellStyle':
        _keys(fields, {
          'padding',
          'decoration',
          'background',
          'alignment',
          'rightToLeft',
          'verticalAlignment',
          'hideEmptyDecoration',
          'minimumHeight',
          'minimumWidth',
        });
        return FlowTableCellStyle(
          padding: fields['padding'] == null
              ? null
              : fields['padding'] as FlowDirectionalBoxInsets,
          decoration: fields['decoration'] == null
              ? null
              : fields['decoration'] as FlowDirectionalBoxDecoration,
          background: fields['background'] == null
              ? null
              : fields['background'] as FlowBackgroundImage,
          alignment: fields['alignment'] == null
              ? null
              : fields['alignment'] as FlowBlockAlignment,
          rightToLeft: fields['rightToLeft'] == null
              ? null
              : fields['rightToLeft'] as bool,
          verticalAlignment:
              fields['verticalAlignment'] as FlowTableCellVerticalAlignment,
          hideEmptyDecoration: fields['hideEmptyDecoration'] as bool,
          minimumHeight: fields['minimumHeight'] == null
              ? null
              : fields['minimumHeight'] as FlowLength,
          minimumWidth: fields['minimumWidth'] == null
              ? null
              : fields['minimumWidth'] as FlowLength,
        );
      case 'FlowTableSpacing':
        _keys(fields, {'horizontal', 'vertical'});
        return FlowTableSpacing(
          horizontal: fields['horizontal'] as FlowLength,
          vertical: fields['vertical'] as FlowLength,
        );
      case 'FlowTableCellSpan':
        _keys(fields, {'columnSpan', 'rowSpan'});
        return FlowTableCellSpan(
          columnSpan: fields['columnSpan'] as int,
          rowSpan: fields['rowSpan'] as int,
        );
      case 'FlowTableRowLayout':
        _keys(fields, {
          'group',
          'sourceIndex',
          'cells',
          'decoration',
          'minimumHeight',
        });
        return FlowTableRowLayout(
          group: fields['group'] as int,
          sourceIndex: fields['sourceIndex'] == null
              ? null
              : fields['sourceIndex'] as int,
          cells: List<FlowTableCellSpan>.unmodifiable(
            (fields['cells'] as List).map((item) => item as FlowTableCellSpan),
          ),
          decoration: fields['decoration'] == null
              ? null
              : fields['decoration'] as FlowDirectionalBoxDecoration,
          minimumHeight: fields['minimumHeight'] == null
              ? null
              : fields['minimumHeight'] as FlowLength,
        );
      case 'FlowTableTrackLayout':
        _keys(fields, {'start', 'span', 'decoration', 'minimumWidth'});
        return FlowTableTrackLayout(
          start: fields['start'] as int,
          span: fields['span'] as int,
          decoration: fields['decoration'] == null
              ? null
              : fields['decoration'] as FlowDirectionalBoxDecoration,
          minimumWidth: fields['minimumWidth'] == null
              ? null
              : fields['minimumWidth'] as FlowLength,
        );
      case 'FlowTable':
        _keys(fields, {
          'rows',
          'cellInlines',
          'cellStyles',
          'rightToLeft',
          'spacing',
          'rowLayout',
          'collapsedBorders',
          'decoration',
          'declaredColumns',
          'columnLayout',
          'columnGroups',
          'rowGroups',
          'background',
        });
        return FlowTable(
          rows: List<List<String>>.unmodifiable(
            (fields['rows'] as List).map(
              (item) => List<String>.unmodifiable(
                (item as List).map((item) => item as String),
              ),
            ),
          ),
          cellInlines: List<List<List<FlowInline>>>.unmodifiable(
            (fields['cellInlines'] as List).map(
              (item) => List<List<FlowInline>>.unmodifiable(
                (item as List).map(
                  (item) => List<FlowInline>.unmodifiable(
                    (item as List).map((item) => item as FlowInline),
                  ),
                ),
              ),
            ),
          ),
          cellStyles: List<List<FlowTableCellStyle>>.unmodifiable(
            (fields['cellStyles'] as List).map(
              (item) => List<FlowTableCellStyle>.unmodifiable(
                (item as List).map((item) => item as FlowTableCellStyle),
              ),
            ),
          ),
          rightToLeft: fields['rightToLeft'] == null
              ? null
              : fields['rightToLeft'] as bool,
          spacing: fields['spacing'] == null
              ? null
              : fields['spacing'] as FlowTableSpacing,
          rowLayout: List<FlowTableRowLayout>.unmodifiable(
            (fields['rowLayout'] as List).map(
              (item) => item as FlowTableRowLayout,
            ),
          ),
          collapsedBorders: fields['collapsedBorders'] as bool,
          decoration: fields['decoration'] == null
              ? null
              : fields['decoration'] as FlowDirectionalBoxDecoration,
          declaredColumns: fields['declaredColumns'] as int,
          columnLayout: List<FlowTableTrackLayout>.unmodifiable(
            (fields['columnLayout'] as List).map(
              (item) => item as FlowTableTrackLayout,
            ),
          ),
          columnGroups: List<FlowTableTrackLayout>.unmodifiable(
            (fields['columnGroups'] as List).map(
              (item) => item as FlowTableTrackLayout,
            ),
          ),
          rowGroups: List<FlowTableTrackLayout>.unmodifiable(
            (fields['rowGroups'] as List).map(
              (item) => item as FlowTableTrackLayout,
            ),
          ),
          background: fields['background'] == null
              ? null
              : fields['background'] as FlowBackgroundImage,
        );
      case 'FlowEmbeddedFont':
        _keys(fields, {'family', 'faces'});
        return FlowEmbeddedFont(
          family: fields['family'] as String,
          faces: List<Uint8List>.unmodifiable(
            (fields['faces'] as List).map((item) => item as Uint8List),
          ),
        );
      case 'FlowLinkTarget':
        _keys(fields, {'chapterIndex', 'anchor', 'isFootnote'});
        return FlowLinkTarget(
          chapterIndex: fields['chapterIndex'] as int,
          anchor: fields['anchor'] == null ? null : fields['anchor'] as String,
          isFootnote: fields['isFootnote'] as bool,
        );
      case 'FlowFootnoteLink':
        _keys(fields, {'label', 'target'});
        return FlowFootnoteLink(
          label: fields['label'] as String,
          target: fields['target'] as FlowLinkTarget,
        );
      case 'FlowFootnote':
        _keys(fields, {'text', 'links'});
        return FlowFootnote(
          text: fields['text'] as String,
          links: List<FlowFootnoteLink>.unmodifiable(
            (fields['links'] as List).map((item) => item as FlowFootnoteLink),
          ),
        );
      case 'FlowFormula':
        _keys(fields, {'tex', 'alternativeText', 'displayStyle'});
        return FlowFormula(
          tex: fields['tex'] == null ? null : fields['tex'] as String,
          alternativeText: fields['alternativeText'] as String,
          displayStyle: fields['displayStyle'] as bool,
        );
      case 'FlowLength':
        _keys(fields, {'value', 'unit'});
        return FlowLength(
          (fields['value'] as num).toDouble(),
          fields['unit'] as FlowLengthUnit,
        );
      case 'FlowBoxInsets':
        _keys(fields, {'top', 'right', 'bottom', 'left'});
        return FlowBoxInsets(
          top: fields['top'] as FlowLength,
          right: fields['right'] as FlowLength,
          bottom: fields['bottom'] as FlowLength,
          left: fields['left'] as FlowLength,
        );
      case 'FlowDirectionalBoxInsets':
        _keys(fields, {'leftToRight', 'rightToLeft'});
        return FlowDirectionalBoxInsets(
          leftToRight: fields['leftToRight'] as FlowBoxInsets,
          rightToLeft: fields['rightToLeft'] as FlowBoxInsets,
        );
      case 'FlowBoxMargin':
        _keys(fields, {'top', 'right', 'bottom', 'left'});
        return FlowBoxMargin(
          top: fields['top'] as FlowLength,
          right: fields['right'] == null ? null : fields['right'] as FlowLength,
          bottom: fields['bottom'] as FlowLength,
          left: fields['left'] == null ? null : fields['left'] as FlowLength,
        );
      case 'FlowDirectionalBoxMargin':
        _keys(fields, {'leftToRight', 'rightToLeft'});
        return FlowDirectionalBoxMargin(
          leftToRight: fields['leftToRight'] as FlowBoxMargin,
          rightToLeft: fields['rightToLeft'] as FlowBoxMargin,
        );
      case 'FlowBoxColor':
        _keys(fields, {'argb'});
        return FlowBoxColor(
          fields['argb'] == null ? null : fields['argb'] as int,
        );
      case 'FlowBoxBorderSide':
        _keys(fields, {'width', 'color', 'style'});
        return FlowBoxBorderSide(
          width: fields['width'] as FlowLength,
          color: fields['color'] as FlowBoxColor,
          style: fields['style'] as FlowBoxBorderStyle,
        );
      case 'FlowBoxDecoration':
        _keys(fields, {'backgroundColor', 'top', 'right', 'bottom', 'left'});
        return FlowBoxDecoration(
          backgroundColor: fields['backgroundColor'] == null
              ? null
              : fields['backgroundColor'] as FlowBoxColor,
          top: fields['top'] as FlowBoxBorderSide,
          right: fields['right'] as FlowBoxBorderSide,
          bottom: fields['bottom'] as FlowBoxBorderSide,
          left: fields['left'] as FlowBoxBorderSide,
        );
      case 'FlowDirectionalBoxDecoration':
        _keys(fields, {'leftToRight', 'rightToLeft'});
        return FlowDirectionalBoxDecoration(
          leftToRight: fields['leftToRight'] as FlowBoxDecoration,
          rightToLeft: fields['rightToLeft'] as FlowBoxDecoration,
        );
      case 'FlowBackgroundImage':
        _keys(fields, {'bytes', 'fit', 'repeat', 'x', 'y'});
        return FlowBackgroundImage(
          bytes: fields['bytes'] as Uint8List,
          fit: fields['fit'] as FlowBackgroundFit,
          repeat: fields['repeat'] as FlowBackgroundRepeat,
          x: (fields['x'] as num).toDouble(),
          y: (fields['y'] as num).toDouble(),
        );
      case 'FlowBlock.text':
        _keys(fields, {
          'inlines',
          'kind',
          'headingLevel',
          'depth',
          'marker',
          'markerSeparator',
          'markerMode',
          'markerOutside',
          'markerImage',
          'markerParts',
          'alignment',
          'rightToLeft',
          'boxKind',
          'fontWeight',
          'fontStyle',
          'fontFamilies',
        });
        if (const {
          FlowBlockKind.image,
          FlowBlockKind.table,
          FlowBlockKind.formula,
          FlowBlockKind.divider,
          FlowBlockKind.group,
        }.contains(fields['kind'])) {
          throw const FormatException('Invalid internal text block kind');
        }
        return FlowBlock.text(
          List<FlowInline>.unmodifiable(
            (fields['inlines'] as List).map((item) => item as FlowInline),
          ),
          kind: fields['kind'] as FlowBlockKind,
          headingLevel: fields['headingLevel'] as int,
          depth: fields['depth'] as int,
          marker: fields['marker'] == null ? null : fields['marker'] as String,
          markerSeparator: fields['markerSeparator'] as String,
          markerMode: fields['markerMode'] as FlowListMarkerMode,
          markerOutside: fields['markerOutside'] == null
              ? null
              : fields['markerOutside'] as bool,
          markerImage: fields['markerImage'] == null
              ? null
              : fields['markerImage'] as FlowListMarkerImage,
          markerParts: fields['markerParts'] == null
              ? null
              : List<FlowListMarkerPart>.unmodifiable(
                  (fields['markerParts'] as List).map(
                    (item) => item as FlowListMarkerPart,
                  ),
                ),
          alignment: fields['alignment'] == null
              ? null
              : fields['alignment'] as FlowBlockAlignment,
          rightToLeft: fields['rightToLeft'] == null
              ? null
              : fields['rightToLeft'] as bool,
          boxKind: fields['boxKind'] == null
              ? null
              : fields['boxKind'] as FlowBlockKind,
          fontWeight: fields['fontWeight'] == null
              ? null
              : fields['fontWeight'] as int,
          fontStyle: fields['fontStyle'] == null
              ? null
              : fields['fontStyle'] as FlowFontStyle,
          fontFamilies: fields['fontFamilies'] == null
              ? null
              : List<String>.unmodifiable(
                  (fields['fontFamilies'] as List).map(
                    (item) => item as String,
                  ),
                ),
        );
      case 'FlowBlock.image':
        _keys(fields, {
          'imageBytes',
          'alternativeText',
          'imageMediaType',
          'imageWidth',
          'imageHeight',
        });
        return FlowBlock.image(
          fields['imageBytes'] == null
              ? null
              : fields['imageBytes'] as Uint8List,
          alternativeText: fields['alternativeText'] as String,
          imageMediaType: fields['imageMediaType'] == null
              ? null
              : fields['imageMediaType'] as String,
          imageWidth: fields['imageWidth'] == null
              ? null
              : (fields['imageWidth'] as num).toDouble(),
          imageHeight: fields['imageHeight'] == null
              ? null
              : (fields['imageHeight'] as num).toDouble(),
        );
      case 'FlowBlock.table':
        _keys(fields, {'table'});
        return FlowBlock.table(fields['table'] as FlowTable);
      case 'FlowBlock.divider':
        _keys(fields, {});
        return FlowBlock.divider();
      case 'FlowBlock.formula':
        _keys(fields, {'formula'});
        return FlowBlock.formula(fields['formula'] as FlowFormula);
      case 'FlowBlock.group':
        _keys(fields, {
          'children',
          'background',
          'padding',
          'margin',
          'boxKind',
          'isListContainer',
          'decoration',
        });
        return FlowBlock.group(
          List<FlowBlock>.unmodifiable(
            (fields['children'] as List).map((item) => item as FlowBlock),
          ),
          background: fields['background'] == null
              ? null
              : fields['background'] as FlowBackgroundImage,
          padding: fields['padding'] == null
              ? null
              : fields['padding'] as FlowDirectionalBoxInsets,
          margin: fields['margin'] == null
              ? null
              : fields['margin'] as FlowDirectionalBoxMargin,
          boxKind: fields['boxKind'] == null
              ? null
              : fields['boxKind'] as FlowBlockKind,
          isListContainer: fields['isListContainer'] as bool,
          decoration: fields['decoration'] == null
              ? null
              : fields['decoration'] as FlowDirectionalBoxDecoration,
        );
      default:
        throw const FormatException('Unknown internal node');
    }
  }
}

// v2 只省略这些固定默认字段；v1 仍要求原完整字段集合。
const _fieldDefaults = <String, Map<String, Object?>>{
  'FlowInline': {
    'emphasized': false,
    'linkTargetChapterIndex': null,
    'imageBytes': null,
    'imageMimeType': null,
    'table': null,
    'strong': false,
    'fontWeight': null,
    'fontStyle': null,
    'underlined': false,
    'struckThrough': false,
    'decorationLines': null,
    'monospace': false,
    'script': FlowInlineScript.normal,
    'fontFamily': null,
    'fontFamilies': null,
    'linkTarget': null,
    'formula': null,
  },
  'FlowBlock.text': {
    'kind': FlowBlockKind.paragraph,
    'headingLevel': 1,
    'depth': 0,
    'marker': null,
    'markerSeparator': ' ',
    'markerMode': FlowListMarkerMode.text,
    'markerOutside': null,
    'markerImage': null,
    'markerParts': null,
    'alignment': null,
    'rightToLeft': null,
    'boxKind': null,
    'fontWeight': null,
    'fontStyle': null,
    'fontFamilies': null,
  },
  'FlowBlock.group': {
    'background': null,
    'padding': null,
    'margin': null,
    'boxKind': null,
    'isListContainer': false,
    'decoration': null,
  },
};

// 只共享没有正文／资源／递归内容的不可变值对象，不能用引用扩张内容树。
bool _isSharedStyle(Object? value) => switch (value) {
  FlowLength() ||
  FlowBoxInsets() ||
  FlowDirectionalBoxInsets() ||
  FlowBoxMargin() ||
  FlowDirectionalBoxMargin() ||
  FlowBoxColor() ||
  FlowBoxBorderSide() ||
  FlowBoxDecoration() ||
  FlowDirectionalBoxDecoration() ||
  FlowTableSpacing() ||
  FlowTableCellStyle() => true,
  _ => false,
};

void _keys(Map<String, dynamic> fields, Set<String> expected) {
  if (fields.length != expected.length ||
      !fields.keys.every(expected.contains)) {
    throw const FormatException('Invalid internal fields');
  }
}

void _validate(Object value) {
  void require(bool condition) {
    if (!condition) {
      throw const FormatException('Invalid internal document value');
    }
  }

  void weight(int? value) => require(
    value == null || value >= 100 && value <= 900 && value % 100 == 0,
  );
  switch (value) {
    case FlowDocument():
      require(value.chapters.isNotEmpty && value.chapters.length <= 4096);
      final keys = <String>{};
      for (final (index, chapter) in value.chapters.indexed) {
        require(
          chapter.index == index &&
              chapter.sourceKey?.isNotEmpty == true &&
              keys.add(chapter.sourceKey!),
        );
      }
      for (final entry in value.tableOfContents) {
        require(
          entry.chapterIndex >= 0 && entry.chapterIndex < value.chapters.length,
        );
      }
    case FlowChapter():
      require(value.transitionalHtml == null);
      require(
        value.estimatedCharacterCount == null ||
            value.estimatedCharacterCount! >= 0,
      );
      if (value.blocks.isNotEmpty) {
        require(
          FlowTextIndex.normalize(value.text) ==
              FlowTextIndex.normalize(flowBlocksText(value.blocks)),
        );
      }
    case FlowBlock():
      weight(value.fontWeight);
      require(
        value.depth >= 0 && value.headingLevel >= 1 && value.headingLevel <= 6,
      );
      for (final dimension in [value.imageWidth, value.imageHeight]) {
        require(dimension == null || dimension.isFinite && dimension >= 0);
      }
    case FlowInline():
      weight(value.fontWeight);
    case FlowLength():
      require(value.value.isFinite);
    case FlowBoxInsets():
      require(
        [
          value.top,
          value.right,
          value.bottom,
          value.left,
        ].every((length) => length.value >= 0),
      );
    case FlowBoxBorderSide():
      require(value.width.value >= 0);
    case FlowTableSpacing():
      require(value.horizontal.value >= 0 && value.vertical.value >= 0);
    case FlowTableCellStyle():
      require(
        (value.minimumHeight?.value ?? 0) >= 0 &&
            (value.minimumWidth?.value ?? 0) >= 0,
      );
    case FlowTableRowLayout():
      require(
        value.group >= 0 &&
            (value.sourceIndex == null || value.sourceIndex! >= 0) &&
            (value.minimumHeight?.value ?? 0) >= 0,
      );
    case FlowBoxColor():
      require(
        value.argb == null || value.argb! >= 0 && value.argb! <= 0xffffffff,
      );
    case FlowTableCellSpan():
      require(
        value.columnSpan > 0 &&
            value.columnSpan <= 1000 &&
            value.rowSpan >= 0 &&
            value.rowSpan <= 65534,
      );
    case FlowTableTrackLayout():
      require(
        value.start >= 0 &&
            value.span > 0 &&
            (value.minimumWidth?.value ?? 0) >= 0,
      );
    case FlowTable():
      require(value.declaredColumns >= 0);
    case FlowLinkTarget():
      require(value.chapterIndex >= 0);
    default:
      break;
  }
}

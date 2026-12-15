import 'package:fbooks/application/reader/flow_formula_codec.dart';
import 'package:fbooks/domain/reading/flow_formula.dart';
import 'package:html/dom.dart' as dom;

String _name(dom.Element element) => element.localName!.split(':').last;

bool isMathMlRoot(dom.Element element) {
  if (_name(element) != 'math') return false;
  final name = element.localName!;
  if (!name.contains(':')) return true;
  final prefix = name.split(':').first;
  for (
    dom.Element? ancestor = element;
    ancestor != null;
    ancestor = ancestor.parent
  ) {
    final declaration = ancestor.attributes.entries
        .where((entry) => entry.key.toString() == 'xmlns:$prefix')
        .firstOrNull
        ?.value;
    if (declaration != null) {
      return declaration == 'http://www.w3.org/1998/Math/MathML';
    }
  }
  return false;
}

/// 转换受控的 Presentation MathML，未知结构保留明确的公式失败状态。
FlowFormula parseMathMlFormula(dom.Element root) {
  var count = 0;
  final display =
      root.attributes['display'] == 'block' ||
      root.attributes['displaystyle'] == 'true';
  final alternative = String.fromCharCodes(
    (root.attributes['alttext'] ?? '').runes.take(512),
  );
  try {
    if (root.outerHtml.length > 32768) {
      throw const FormatException('MathML exceeds source budget');
    }
    String convert(dom.Element node, int depth) {
      if (++count > 512 || depth > 32) {
        throw const FormatException('MathML structure exceeds budget');
      }
      final name = _name(node);
      final children = node.children;
      if (name == 'semantics') {
        final presentation = children
            .where(
              (child) => !const {
                'annotation',
                'annotation-xml',
              }.contains(_name(child)),
            )
            .firstOrNull;
        if (presentation == null) {
          throw const FormatException('Missing MathML presentation');
        }
        return convert(presentation, depth + 1);
      }
      if (const {'mi', 'mn', 'mo', 'mtext', 'ms'}.contains(name)) {
        if (children.isNotEmpty) {
          throw const FormatException('Unsupported MathML token content');
        }
        final text = node.text.trim();
        if (text.length > 4096) {
          throw const FormatException('MathML token exceeds budget');
        }
        final escaped = _literal(text);
        final token = name == 'mtext' || name == 'ms'
            ? '\\text{$escaped}'
            : name == 'mi' &&
                  text.runes.length > 1 &&
                  node.attributes['mathvariant'] == null
            ? '\\mathrm{$escaped}'
            : escaped;
        return _variant(node.attributes['mathvariant'], token);
      }
      final parts = [for (final child in children) convert(child, depth + 1)];
      void require(int length) {
        if (parts.length != length) {
          throw const FormatException('Invalid MathML child count');
        }
      }

      final String result;
      switch (name) {
        case 'math':
        case 'mrow':
          result = _row(children, parts);
        case 'mstyle':
        case 'mpadded':
        case 'mtd':
          result = parts.join();
        case 'mfrac':
          require(2);
          final thickness = node.attributes['linethickness'];
          final fraction =
              thickness != null &&
                  RegExp(r'^0(?:\.0+)?(?:px|pt|em|ex|%)?$')
                      .hasMatch(thickness.trim())
              ? r'\genfrac{}{}{0pt}{}'
              : r'\frac';
          result = '$fraction{${parts[0]}}{${parts[1]}}';
        case 'msqrt':
          if (parts.isEmpty) {
            throw const FormatException('Missing MathML radicand');
          }
          result = '\\sqrt{${parts.join()}}';
        case 'mroot':
          require(2);
          result = '\\sqrt[${parts[1]}]{${parts[0]}}';
        case 'msub':
          require(2);
          result = '{${parts[0]}}_{${parts[1]}}';
        case 'msup':
          require(2);
          result = '{${parts[0]}}^{${parts[1]}}';
        case 'msubsup':
          require(3);
          result = '{${parts[0]}}_{${parts[1]}}^{${parts[2]}}';
        case 'munder':
          require(2);
          result = '\\underset{${parts[1]}}{${parts[0]}}';
        case 'mover':
          require(2);
          final accent = node.attributes['accent'] == 'false'
              ? null
              : const {
                  '^': r'\widehat',
                  '~': r'\widetilde',
                  '¯': r'\overline',
                  '‾': r'\overline',
                  '→': r'\overrightarrow',
                  '˙': r'\dot',
                  '¨': r'\ddot',
                }[children[1].text.trim()];
          result = accent == null
              ? '\\overset{${parts[1]}}{${parts[0]}}'
              : '$accent{${parts[0]}}';
        case 'munderover':
          require(3);
          result =
              '\\overset{${parts[2]}}{\\underset{${parts[1]}}{${parts[0]}}}';
        case 'mfenced':
          final separators = (node.attributes['separators'] ?? ',')
              .replaceAll(RegExp(r'\s+'), '')
              .runes
              .toList();
          final content = StringBuffer();
          for (var index = 0; index < parts.length; index++) {
            if (index > 0 && separators.isNotEmpty) {
              final separator =
                  separators[(index - 1).clamp(0, separators.length - 1)];
              content.write(_literal(String.fromCharCode(separator)));
            }
            content.write(parts[index]);
          }
          result = _fenced(
            node.attributes['open'] ?? '(',
            node.attributes['close'] ?? ')',
            content.toString(),
          );
        case 'mtable':
          if (children.isEmpty ||
              children.any(
                (row) =>
                    _name(row) != 'mtr' ||
                    row.children.any((cell) => _name(cell) != 'mtd'),
              )) {
            throw const FormatException('Unsupported MathML matrix');
          }
          final columns = children.first.children.length;
          if (columns == 0 ||
              children.any((row) => row.children.length != columns)) {
            throw const FormatException('Nonrectangular MathML matrix');
          }
          result = '\\begin{matrix}${parts.join(r' \\ ')}\\end{matrix}';
        case 'mtr':
          result = parts.join(' & ');
        case 'mspace':
          result = r'\;';
        case 'mphantom':
          result = '\\phantom{${parts.join()}}';
        case 'menclose':
          final command = const {
            'box': r'\boxed',
            'radical': r'\sqrt',
            'top': r'\overline',
            'bottom': r'\underline',
          }[node.attributes['notation']?.trim()];
          if (command == null || parts.isEmpty) {
            throw const FormatException('Unsupported MathML enclosure');
          }
          result = '$command{${_row(children, parts)}}';
        default:
          throw FormatException('Unsupported MathML element $name');
      }
      return _variant(node.attributes['mathvariant'], result);
    }

    final tex = convert(root, 0);
    if (tex.isEmpty || tex.length > maxFormulaTexLength) {
      throw const FormatException('Invalid MathML output');
    }
    return FlowFormula(
      tex: tex,
      alternativeText: alternative.isEmpty
          ? String.fromCharCodes(tex.runes.take(512))
          : alternative,
      displayStyle: display,
    );
  } on FormatException {
    return FlowFormula(
      tex: null,
      alternativeText: alternative,
      displayStyle: display,
    );
  }
}

String _row(List<dom.Element> children, List<String> parts) {
  if (children.length >= 2 &&
      _name(children.first) == 'mo' &&
      _name(children.last) == 'mo' &&
      children.first.attributes['stretchy'] != 'false' &&
      children.last.attributes['stretchy'] != 'false') {
    final open = children.first.text.trim();
    final close = children.last.text.trim();
    if (const {
          '(': ')',
          '[': ']',
          '{': '}',
          '|': '|',
          '⌈': '⌉',
          '⌊': '⌋',
          '⟨': '⟩',
        }[open] ==
        close) {
      return _fenced(open, close, parts.sublist(1, parts.length - 1).join());
    }
  }
  return parts.join();
}

String _fenced(String open, String close, String content) {
  const delimiters = {
    '': '.',
    '(': '(',
    ')': ')',
    '[': '[',
    ']': ']',
    '{': r'\{',
    '}': r'\}',
    '|': '|',
    '‖': r'\Vert',
    '⌈': r'\lceil',
    '⌉': r'\rceil',
    '⌊': r'\lfloor',
    '⌋': r'\rfloor',
    '⟨': r'\langle',
    '⟩': r'\rangle',
  };
  if (!delimiters.containsKey(open) || !delimiters.containsKey(close)) {
    throw const FormatException('Unsupported MathML fence');
  }
  return '\\left${delimiters[open]} $content\\right${delimiters[close]}';
}

String _variant(String? variant, String content) {
  const commands = {
    'normal': r'\mathrm',
    'bold': r'\mathbf',
    'italic': r'\mathit',
    'bold-italic': r'\boldsymbol',
    'double-struck': r'\mathbb',
    'script': r'\mathcal',
    'fraktur': r'\mathfrak',
    'sans-serif': r'\mathsf',
    'monospace': r'\mathtt',
  };
  final command = commands[variant];
  return command == null ? content : '$command{$content}';
}

String _literal(String value) {
  const replacements = {
    r'\': r'\backslash{}',
    '{': r'\{',
    '}': r'\}',
    '_': r'\_',
    '%': r'\%',
    '#': r'\#',
    r'$': r'\$',
    '&': r'\&',
    '^': r'\textasciicircum{}',
    '~': r'\textasciitilde{}',
    '−': '-',
    '×': r'\times ',
    '÷': r'\div ',
    '≤': r'\leq ',
    '≥': r'\geq ',
    '≠': r'\neq ',
    '±': r'\pm ',
    '∓': r'\mp ',
    '∞': r'\infty ',
    '∑': r'\sum ',
    '∏': r'\prod ',
    '∫': r'\int ',
    '∂': r'\partial ',
    '∇': r'\nabla ',
    '∈': r'\in ',
    '∉': r'\notin ',
    '⊂': r'\subset ',
    '⊆': r'\subseteq ',
    '∪': r'\cup ',
    '∩': r'\cap ',
    '→': r'\to ',
    '←': r'\leftarrow ',
    '↔': r'\leftrightarrow ',
    '⇒': r'\Rightarrow ',
    '∀': r'\forall ',
    '∃': r'\exists ',
    '∅': r'\emptyset ',
    '·': r'\cdot ',
    '…': r'\ldots ',
    '⋯': r'\cdots ',
    '⁡': r'\,',
    '⁢': r'\,',
    '⁣': r'\,',
    '⁤': r'\,',
  };
  return value.runes.map((rune) {
    final character = String.fromCharCode(rune);
    return replacements[character] ?? character;
  }).join();
}

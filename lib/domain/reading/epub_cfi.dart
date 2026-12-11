enum EpubCfiProblem { invalidSyntax, unsupportedFeature, budgetExceeded }

class EpubCfiException implements Exception {
  const EpubCfiException(this.problem);
  final EpubCfiProblem problem;
  @override
  String toString() => 'EPUB CFI: ${problem.name}';
}

class EpubCfiAssertion {
  EpubCfiAssertion({
    Iterable<String> values = const [],
    Map<String, List<String>> parameters = const {},
  }) : values = List.unmodifiable(values),
       parameters = Map.unmodifiable({
         for (final entry in parameters.entries)
           entry.key: List<String>.unmodifiable(entry.value),
       });
  final List<String> values;
  final Map<String, List<String>> parameters;
  @override
  String toString() =>
      '[${values.map(_escape).join(',')}${parameters.entries.map((e) => ';${_escape(e.key)}=${e.value.map(_escape).join(',')}').join()}]';
}

class EpubCfiStep {
  const EpubCfiStep(this.index, {this.assertion});
  final int index;
  final EpubCfiAssertion? assertion;
  bool get isText => index.isOdd;
  @override
  String toString() => '/$index${assertion ?? ''}';
}

class EpubCfiSegment {
  EpubCfiSegment({
    required Iterable<EpubCfiStep> steps,
    this.offset,
    this.assertion,
  }) : steps = List.unmodifiable(steps);
  final List<EpubCfiStep> steps;
  final int? offset;
  final EpubCfiAssertion? assertion;
  @override
  String toString() =>
      '${steps.join()}${offset == null ? '' : ':$offset'}${assertion ?? ''}';
}

class EpubCfiPath {
  EpubCfiPath(Iterable<EpubCfiSegment> segments)
    : segments = List.unmodifiable(segments);
  final List<EpubCfiSegment> segments;

  /// 范围子路径接在公共父路径最后一个节点后，保留文档跳转边界。
  EpubCfiPath append(EpubCfiPath suffix) {
    if (suffix.segments.isEmpty) return this;
    if (segments.isEmpty) return suffix;
    final last = segments.last;
    if (last.offset != null) {
      throw const EpubCfiException(EpubCfiProblem.invalidSyntax);
    }
    final first = suffix.segments.first;
    return EpubCfiPath([
      ...segments.take(segments.length - 1),
      EpubCfiSegment(
        steps: [...last.steps, ...first.steps],
        offset: first.offset,
        assertion: first.assertion,
      ),
      ...suffix.segments.skip(1),
    ]);
  }

  /// 只比较路径和偏移；ID、文本断言与 side bias 均不参与排序。
  int compareTo(EpubCfiPath other) {
    List<(int, int)> tokens(EpubCfiPath path) => [
      for (final (i, segment) in path.segments.indexed) ...[
        if (i > 0) (3, 0),
        for (final step in segment.steps) (1, step.index),
        if (segment.offset != null) (0, segment.offset!),
        if (i == path.segments.length - 1 &&
            segment.offset == null &&
            segment.steps.isNotEmpty &&
            segment.steps.last.isText)
          (0, 0),
      ],
    ];
    final a = tokens(this);
    final b = tokens(other);
    final length = a.length < b.length ? a.length : b.length;
    for (var i = 0; i < length; i++) {
      final kind = a[i].$1.compareTo(b[i].$1);
      if (kind != 0) return kind;
      final value = a[i].$2.compareTo(b[i].$2);
      if (value != 0) return value;
    }
    return a.length.compareTo(b.length);
  }

  @override
  String toString() => segments.join('!');
}

/// CFI 1.1 文本点与简单范围的协议树；不把 CFI 当作来源或版本身份。
class EpubCfi {
  EpubCfi({required this.parent, this.start, this.end});
  factory EpubCfi.parse(String value) => _Parser(value).parse();
  final EpubCfiPath parent;
  final EpubCfiPath? start;
  final EpubCfiPath? end;
  bool get isRange => start != null;
  EpubCfiPath get startPath => start == null ? parent : parent.append(start!);
  EpubCfiPath get endPath => end == null ? parent : parent.append(end!);
  @override
  String toString() => 'epubcfi($parent${isRange ? ',$start,$end' : ''})';
}

String _escape(String value) =>
    value.replaceAllMapped(RegExp(r'[\^\[\](),;=]'), (match) => '^${match[0]}');

class _Parser {
  _Parser(this.input);
  final String input;
  var at = 0;
  var steps = 0;
  String get current => at < input.length ? input[at] : '';
  Never invalid() => throw const EpubCfiException(EpubCfiProblem.invalidSyntax);
  Never unsupported() =>
      throw const EpubCfiException(EpubCfiProblem.unsupportedFeature);

  EpubCfi parse() {
    if (input.length > 16384) {
      throw const EpubCfiException(EpubCfiProblem.budgetExceeded);
    }
    if (!input.startsWith('epubcfi(') || !input.endsWith(')')) invalid();
    at = 8;
    final parent = path(requireStep: true);
    EpubCfiPath? start;
    EpubCfiPath? end;
    if (current == ',') {
      if (parent.segments.last.offset != null) invalid();
      at++;
      start = path(requireStep: false);
      if (current != ',') invalid();
      at++;
      end = path(requireStep: false);
    }
    if (current != ')' || at != input.length - 1) invalid();
    final result = EpubCfi(parent: parent, start: start, end: end);
    if (result.isRange) {
      if (result.startPath.compareTo(result.endPath) > 0) invalid();
      for (final path in [result.startPath, result.endPath]) {
        for (final segment in path.segments) {
          if (segment.assertion?.parameters.containsKey('s') == true ||
              segment.steps.any(
                (s) => s.assertion?.parameters.containsKey('s') == true,
              )) {
            invalid();
          }
        }
      }
    }
    return result;
  }

  EpubCfiPath path({required bool requireStep}) {
    final segments = <EpubCfiSegment>[];
    var redirected = false;
    while (true) {
      final nodes = <EpubCfiStep>[];
      while (current == '/') {
        at++;
        final index = integer();
        if (++steps > 256) {
          throw const EpubCfiException(EpubCfiProblem.budgetExceeded);
        }
        nodes.add(
          EpubCfiStep(index, assertion: current == '[' ? assertion() : null),
        );
      }
      int? offset;
      EpubCfiAssertion? location;
      if (current == ':') {
        at++;
        offset = integer();
        if (current == '[') location = assertion();
      }
      if (current == '~' || current == '@') unsupported();
      if (requireStep && segments.isEmpty && nodes.isEmpty) invalid();
      if (nodes.isEmpty && offset == null) {
        if (redirected || requireStep) invalid();
        return EpubCfiPath(segments);
      }
      segments.add(
        EpubCfiSegment(steps: nodes, offset: offset, assertion: location),
      );
      if (current != '!') break;
      if (offset != null || nodes.isEmpty) invalid();
      at++;
      redirected = true;
    }
    return EpubCfiPath(segments);
  }

  int integer() {
    final start = at;
    while (at < input.length &&
        input.codeUnitAt(at) >= 48 &&
        input.codeUnitAt(at) <= 57) {
      at++;
    }
    if (start == at || (at - start > 1 && input[start] == '0')) invalid();
    final number = int.tryParse(input.substring(start, at));
    if (number == null) unsupported();
    return number;
  }

  String value() {
    final result = StringBuffer();
    while (current.isNotEmpty && ![']', ',', ';', '='].contains(current)) {
      if (current == '^') {
        at++;
        if (!['^', '[', ']', '(', ')', ',', ';', '='].contains(current)) {
          invalid();
        }
      } else if (current == '[' || current == '(' || current == ')') {
        invalid();
      }
      result.write(current);
      at++;
    }
    return result.toString();
  }

  EpubCfiAssertion assertion() {
    at++;
    final values = <String>[];
    final parameters = <String, List<String>>{};
    if (current != ';') {
      final first = value();
      if (current == ',') {
        values.add(first);
        at++;
        final second = value();
        if (second.isEmpty) invalid();
        values.add(second);
      } else {
        if (first.isEmpty) invalid();
        values.add(first);
      }
    }
    while (current == ';') {
      at++;
      final key = value();
      if (key.isEmpty ||
          RegExp(r'\s').hasMatch(key) ||
          current != '=' ||
          parameters.containsKey(key)) {
        invalid();
      }
      at++;
      final items = <String>[];
      while (true) {
        final item = value();
        if (item.isEmpty) invalid();
        items.add(item);
        if (current != ',') break;
        at++;
      }
      if (key == 's' &&
          (items.length != 1 || !['a', 'b'].contains(items.single))) {
        invalid();
      }
      parameters[key] = items;
    }
    if (current != ']') invalid();
    at++;
    return EpubCfiAssertion(values: values, parameters: parameters);
  }
}

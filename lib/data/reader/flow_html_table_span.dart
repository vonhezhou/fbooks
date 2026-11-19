/// HTML 非负整数读取允许前置 ASCII 空白和正号，数字结束后停止。
/// 在转成 Dart int 前按十进制位数限幅，超长属性也不会溢出或按跨度分配网格。
int parseFlowHtmlTableSpan(String? source, {bool rows = false}) {
  if (source == null) return 1;
  final match = RegExp(r'^[\t\n\f\r ]*\+?([0-9]+)').firstMatch(source);
  if (match == null) return 1;
  final digits = match[1]!.replaceFirst(RegExp(r'^0+'), '');
  if (digits.isEmpty) return rows ? 0 : 1;
  final limit = rows ? 65534 : 1000;
  if (digits.length > limit.toString().length) return limit;
  final value = int.parse(digits);
  return value > limit ? limit : value;
}

import 'dart:convert';
import 'dart:typed_data';

/// 自生成的未压缩 MOBI6 容器，避免回归依赖网络和外部版权样本。
Uint8List mobiFixture({
  String? body,
  bool encrypted = false,
  bool fixedLayout = false,
}) {
  final source = utf8.encode(
    body ??
        '''<html><head><style>
  p {font-style:italic} .code {white-space:pre-wrap}
  </style></head><body><h1>Fixture</h1>
  <a href="#filepos42">Second section</a>
  <p>Repeated text.</p><p id="filepos42">第二段 😀 stable text.</p>
  <p class="code">a  b\n  c</p><img recindex="1" alt="pixel">
  <p><a href="#duplicate">Ambiguous</a></p>
  <p id="duplicate">One</p><p id="duplicate">Two</p>
  </body></html>''',
  );
  final title = utf8.encode('MOBI Fixture');
  final titleOffset = 16 + 0xe4 + (fixedLayout ? 24 : 0);
  final header = Uint8List(titleOffset + title.length);
  final view = ByteData.sublistView(header);
  view.setUint16(0, 1);
  view.setUint32(4, source.length);
  view.setUint16(8, 1);
  view.setUint16(10, 4096);
  view.setUint16(12, encrypted ? 1 : 0);
  header.setRange(16, 20, ascii.encode('MOBI'));
  view.setUint32(20, 0xe4);
  view.setUint32(28, 65001);
  view.setUint32(36, 6);
  view.setUint32(0x54, titleOffset);
  view.setUint32(0x58, title.length);
  view.setUint32(0x68, 6);
  view.setUint32(0x6c, 2);
  if (fixedLayout) {
    view.setUint32(0x80, 0x40);
    const start = 16 + 0xe4;
    header.setRange(start, start + 4, ascii.encode('EXTH'));
    view.setUint32(start + 4, 24);
    view.setUint32(start + 8, 1);
    view.setUint32(start + 12, 122);
    view.setUint32(start + 16, 12);
    header.setRange(start + 20, start + 24, ascii.encode('true'));
  }
  header.setRange(titleOffset, header.length, title);
  final image = base64.decode(
    'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7',
  );
  final records = [header, source, image];
  final tableEnd = 78 + records.length * 8 + 2;
  final bytes = Uint8List(
    tableEnd + records.fold<int>(0, (sum, r) => sum + r.length),
  );
  final pdb = ByteData.sublistView(bytes);
  bytes.setRange(0, title.length, title);
  bytes.setRange(60, 68, ascii.encode('BOOKMOBI'));
  pdb.setUint16(76, records.length);
  var offset = tableEnd;
  for (final (index, record) in records.indexed) {
    pdb.setUint32(78 + index * 8, offset);
    bytes.setRange(offset, offset + record.length, record);
    offset += record.length;
  }
  return bytes;
}

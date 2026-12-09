import 'dart:convert';
import 'dart:typed_data';

Uint8List audioCoverFixture() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEElEQVR4nGNQSusAIgYIBQAcNgRBmPafpAAAAABJRU5ErkJggg==',
);
List<int> syncSafe(int size) => [
  size >> 21 & 127,
  size >> 14 & 127,
  size >> 7 & 127,
  size & 127,
];
Uint8List audioTagFixture({
  String title = 'Chapter',
  String? album = 'Book',
  String? author = 'Author',
  String? series = 'Series',
  String? seriesNumber = '1',
  int track = 1,
  int disc = 1,
  Uint8List? cover,
  int version = 3,
  bool utf16 = false,
  bool unsync = false,
}) {
  List<int> text(String value) => utf16
      ? [
          1,
          255,
          254,
          ...value.codeUnits.expand((u) => [u & 255, u >> 8]),
        ]
      : [3, ...utf8.encode(value)];
  List<int> frame(String id, List<int> data) {
    if (version == 2) {
      id = {
        'TIT2': 'TT2',
        'TALB': 'TAL',
        'TPE1': 'TP1',
        'TRCK': 'TRK',
        'TPOS': 'TPA',
        'TXXX': 'TXX',
        'APIC': 'PIC',
      }[id]!;
      return [
        ...ascii.encode(id),
        data.length >> 16 & 255,
        data.length >> 8 & 255,
        data.length & 255,
        ...data,
      ];
    }
    return [
      ...ascii.encode(id),
      ...(version == 4
          ? syncSafe(data.length)
          : (ByteData(4)..setUint32(0, data.length)).buffer.asUint8List()),
      0,
      0,
      ...data,
    ];
  }

  final content = <int>[
    ...frame('TIT2', text(title)),
    if (album != null) ...frame('TALB', text(album)),
    if (author != null) ...frame('TPE1', text(author)),
    ...frame('TRCK', text('$track/20')),
    ...frame('TPOS', text('$disc/3')),
    if (series != null) ...frame('TXXX', text('SERIES\u0000$series')),
    if (seriesNumber != null)
      ...frame('TXXX', text('SERIES-PART\u0000$seriesNumber')),
    if (cover != null)
      ...frame('APIC', [
        0,
        ...(version == 2
            ? ascii.encode('PNG')
            : [...ascii.encode('image/png'), 0]),
        3,
        0,
        ...cover,
      ]),
  ];
  final body = unsync
      ? [
          for (final b in content) ...[b, if (b == 255) 0],
        ]
      : content;
  return Uint8List.fromList([
    ...ascii.encode('ID3'),
    version,
    0,
    unsync ? 128 : 0,
    ...syncSafe(body.length),
    ...body,
    255,
    251,
    144,
    0,
  ]);
}

Uint8List audioBox(String type, List<int> payload) => Uint8List.fromList([
  ...(ByteData(4)..setUint32(0, payload.length + 8)).buffer.asUint8List(),
  ...latin1.encode(type),
  ...payload,
]);
Uint8List mp4TagFixture({Uint8List? cover}) {
  List<int> tag(String key, List<int> value) =>
      audioBox(key, audioBox('data', [0, 0, 0, 1, 0, 0, 0, 0, ...value]));
  List<int> custom(String key, String value) => audioBox('----', [
    ...audioBox('mean', [0, 0, 0, 0, ...utf8.encode('com.apple.iTunes')]),
    ...audioBox('name', [0, 0, 0, 0, ...utf8.encode(key)]),
    ...audioBox('data', [0, 0, 0, 1, 0, 0, 0, 0, ...utf8.encode(value)]),
  ]);
  return audioBox(
    'moov',
    audioBox(
      'udta',
      audioBox('meta', [
        0,
        0,
        0,
        0,
        ...audioBox('ilst', [
          ...tag('©nam', utf8.encode('第一章')),
          ...tag('©alb', utf8.encode('第一卷')),
          ...tag('©ART', utf8.encode('作者')),
          ...tag('trkn', [0, 0, 0, 2, 0, 20, 0, 0]),
          ...tag('disk', [0, 0, 0, 1, 0, 3]),
          ...custom('SERIES', '冒险系列'),
          ...custom('SERIES-PART', '1.5'),
          if (cover != null) ...tag('covr', cover),
        ]),
      ]),
    ),
  );
}

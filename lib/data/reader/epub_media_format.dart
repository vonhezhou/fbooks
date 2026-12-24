import 'dart:typed_data';

/// 仅允许可识别的本地媒体容器。容器内的编码由本机播放器判定。
String? epubMediaExtension(String mime) => switch (mime) {
  'audio/mpeg' || 'audio/mp3' => 'mp3',
  'audio/mp4' || 'audio/x-m4a' || 'audio/m4a' => 'm4a',
  'audio/aac' || 'audio/aacp' => 'aac',
  'audio/wav' || 'audio/x-wav' || 'audio/wave' => 'wav',
  'audio/flac' || 'audio/x-flac' => 'flac',
  'audio/ogg' || 'audio/opus' => 'ogg',
  'audio/aiff' || 'audio/x-aiff' => 'aiff',
  'audio/webm' || 'video/webm' => 'webm',
  'video/mp4' || 'video/x-m4v' => 'mp4',
  'video/quicktime' => 'mov',
  'video/mpeg' => 'mpg',
  'video/x-matroska' => 'mkv',
  'video/x-msvideo' => 'avi',
  'video/ogg' => 'ogv',
  'video/3gpp' || 'audio/3gpp' => '3gp',
  _ => null,
};

bool matchesEpubMedia(String mime, Uint8List bytes) {
  bool at(int offset, String signature) {
    if (bytes.length < offset + signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[offset + i] != signature.codeUnitAt(i)) return false;
    }
    return true;
  }

  if (bytes.length < 4) return false;
  return switch (epubMediaExtension(mime)) {
    'mp3' => at(0, 'ID3') || bytes[0] == 0xff && bytes[1] & 0xe0 == 0xe0,
    'aac' => at(0, 'ID3') || bytes[0] == 0xff && bytes[1] & 0xf6 == 0xf0,
    'mp4' || 'm4a' || 'mov' || '3gp' => bytes.length >= 12 && at(4, 'ftyp'),
    'wav' => at(0, 'RIFF') && at(8, 'WAVE'),
    'mpg' => at(0, '\x00\x00\x01\xba') || at(0, '\x00\x00\x01\xb3'),
    'avi' => at(0, 'RIFF') && at(8, 'AVI '),
    'aiff' => at(0, 'FORM') && (at(8, 'AIFF') || at(8, 'AIFC')),
    'flac' => at(0, 'fLaC'),
    'ogg' || 'ogv' => at(0, 'OggS'),
    'webm' || 'mkv' => at(0, '\x1a\x45\xdf\xa3'),
    _ => false,
  };
}

/// KF8 的 embed 引用可省略 MIME，仅在已确认 AUDI/VIDE 类别后使用。
String? inferFlowMediaType(Uint8List bytes, {required bool video}) {
  final types = video
      ? const [
          'video/mp4',
          'video/webm',
          'video/mpeg',
          'video/x-msvideo',
          'video/ogg',
        ]
      : const [
          'audio/mp4',
          'audio/mpeg',
          'audio/wav',
          'audio/flac',
          'audio/ogg',
          'audio/aiff',
          'audio/webm',
        ];
  return types.where((type) => matchesEpubMedia(type, bytes)).firstOrNull;
}

import 'package:fbooks/data/reader/epub_media_overlays.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'SMIL clocks accept clock and timecount forms without losing fractions',
    () {
      expect(
        parseSmilClock('01:02:03.456'),
        const Duration(hours: 1, minutes: 2, seconds: 3, milliseconds: 456),
      );
      expect(
        parseSmilClock('02:03.25'),
        const Duration(minutes: 2, seconds: 3, milliseconds: 250),
      );
      expect(parseSmilClock('npt=450ms'), const Duration(milliseconds: 450));
      expect(parseSmilClock('1.25min'), const Duration(seconds: 75));
      expect(parseSmilClock('0.5h'), const Duration(minutes: 30));
      for (final value in [
        '-1s',
        'NaN',
        'infinity',
        '01:60',
        '1:00:60',
        '1x',
        '',
        '1000000000000000000h',
      ]) {
        expect(
          () => parseSmilClock(value),
          throwsFormatException,
          reason: value,
        );
      }
    },
  );
  test('nested namespaced seq/par retains package paths, order and optional bounds', () {
    final clips = parseSmilClips('overlays/chapter.smil', '''
      <s:smil xmlns:s="http://www.w3.org/ns/SMIL"><s:body><s:seq>
        <s:par><s:text src="../body.xhtml#one"/><s:audio src="../audio/book%20one.m4a" clipBegin="1.25s" clipEnd="00:03.00"/></s:par>
        <s:seq><s:par><s:text src="../body.xhtml#two"/><s:audio src="../audio/book%20one.m4a"/></s:par></s:seq>
      </s:seq></s:body></s:smil>''');
    expect(clips.map((clip) => clip.anchor), ['one', 'two']);
    expect(clips.first.textResource, 'body.xhtml');
    expect(clips.first.audioResource, 'audio/book one.m4a');
    expect(clips.first.begin, const Duration(milliseconds: 1250));
    expect(clips.first.end, const Duration(seconds: 3));
    expect(clips.last.begin, Duration.zero);
    expect(clips.last.end, isNull);
  });
  test('invalid intervals, unsupported structures and remote resources fail explicitly', () {
    for (final par in [
      '<par><text src="body.xhtml#one"/><audio src="a.mp3" clipBegin="4s" clipEnd="2s"/></par>',
      '<par><text src="https://example.com/a#b"/><audio src="a.mp3"/></par>',
      '<par><text src="body.xhtml#one"/><audio src="//example.com/a.mp3"/></par>',
      '<par><text src="body.xhtml#one"/><audio src="a.mp3#t=1"/></par>',
      '<par><text src="body.xhtml#one"/></par>',
      '<excl><audio src="a.mp3"/></excl>',
    ]) {
      expect(
        () => parseSmilClips('overlay.smil', '<smil><body>$par</body></smil>'),
        throwsFormatException,
      );
    }
  });
}

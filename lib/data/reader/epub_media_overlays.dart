import 'dart:convert';

import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:xml/xml.dart';

/// SMIL 时钟值采用非负毫秒，包含 full/partial clock 和单位形式。
Duration parseSmilClock(String value) {
  var input = value.trim();
  if (input.startsWith('npt=')) input = input.substring(4);
  double seconds;
  if (input.contains(':')) {
    final parts = input.split(':');
    if (parts.length < 2 ||
        parts.length > 3 ||
        !RegExp(r'^\d+(?::\d{2}){1,2}(?:\.\d+)?$').hasMatch(input)) {
      throw const FormatException('Invalid SMIL clock');
    }
    final numbers = parts.map(double.parse).toList();
    if (numbers.last >= 60 || (numbers.length == 3 && numbers[1] >= 60)) {
      throw const FormatException('Invalid SMIL clock');
    }
    seconds = numbers.length == 3
        ? numbers[0] * 3600 + numbers[1] * 60 + numbers[2]
        : numbers[0] * 60 + numbers[1];
  } else {
    final match = RegExp(r'^(\d+(?:\.\d+)?)(h|min|ms|s)?$').firstMatch(input);
    if (match == null) throw const FormatException('Invalid SMIL clock');
    seconds =
        double.parse(match[1]!) *
        switch (match[2]) {
          'h' => 3600,
          'min' => 60,
          'ms' => .001,
          _ => 1,
        };
  }
  if (!seconds.isFinite || seconds < 0 || seconds > 315360000) {
    throw const FormatException('SMIL clock exceeds supported duration');
  }
  return Duration(
    microseconds: (seconds * Duration.microsecondsPerSecond).round(),
  );
}

class SmilClip {
  const SmilClip({
    required this.textResource,
    required this.anchor,
    required this.audioResource,
    required this.begin,
    this.end,
  });
  final String textResource;
  final String? anchor;
  final String audioResource;
  final Duration begin;
  final Duration? end;
}

String _localResource(String source, String value) {
  final uri = Uri.tryParse(value);
  final resolved = resolveEpubPath(source, value);
  if (uri == null || uri.hasQuery || resolved == null) {
    throw const FormatException(
      'Media Overlay requires a local package resource',
    );
  }
  return resolved;
}

List<SmilClip> parseSmilClips(String source, String xml) {
  final document = XmlDocument.parse(xml);
  final root = document.rootElement;
  if (root.name.local != 'smil') {
    throw const FormatException('Invalid SMIL document');
  }
  final bodies = root.childElements
      .where((node) => node.name.local == 'body')
      .toList();
  if (bodies.length != 1) {
    throw const FormatException('SMIL body missing or ambiguous');
  }
  final result = <SmilClip>[];
  void visit(XmlElement node) {
    switch (node.name.local) {
      case 'body':
      case 'seq':
        for (final child in node.childElements) {
          visit(child);
        }
      case 'par':
        final text = node.childElements
            .where((child) => child.name.local == 'text')
            .toList();
        final audio = node.childElements
            .where((child) => child.name.local == 'audio')
            .toList();
        if (text.length != 1 ||
            audio.length != 1 ||
            node.childElements.length != 2) {
          throw const FormatException(
            'SMIL par requires one text and one audio resource',
          );
        }
        final textSource = text.single.getAttribute('src');
        final audioSource = audio.single.getAttribute('src');
        if (textSource == null || audioSource == null || audioSource.isEmpty) {
          throw const FormatException('SMIL resource missing');
        }
        final audioUri = Uri.parse(audioSource);
        if (audioUri.hasFragment) {
          throw const FormatException('Audio fragment is unsupported');
        }
        final begin = parseSmilClock(
          audio.single.getAttribute('clipBegin') ?? '0',
        );
        final endText = audio.single.getAttribute('clipEnd');
        final end = endText == null ? null : parseSmilClock(endText);
        if (end != null && end <= begin) {
          throw const FormatException('Invalid SMIL audio interval');
        }
        result.add(
          SmilClip(
            textResource: _localResource(source, textSource),
            anchor: Uri.parse(textSource).fragment.isEmpty
                ? null
                : Uri.parse(textSource).fragment,
            audioResource: _localResource(source, audioSource),
            begin: begin,
            end: end,
          ),
        );
      default:
        throw FormatException('Unsupported SMIL element ${node.name.local}');
    }
  }

  visit(bodies.single);
  if (result.isEmpty) {
    throw const FormatException('SMIL contains no playable clips');
  }
  return result;
}

typedef EpubOverlayResource = ({
  String? mediaType,
  Future<List<int>> Function() read,
});

Map<String, EpubOverlayResource> epubOverlayResources(EpubBookRef book) {
  final content = book.content;
  if (content == null) return const {};
  return {
    for (final resource in content.allFiles.values)
      normalizeEpubPath(resource.fileName ?? ''): (
        mediaType: resource.contentMimeType,
        read: resource.readContentAsBytes,
      ),
  };
}

Future<MediaOverlayPlan?> readEpubMediaOverlays(
  EpubBookRef book,
  List<EpubChapterRef> chapters,
  String revision,
  Future<FlowLinkContent?> Function(FlowLinkTarget) resolve,
) async {
  final package = book.schema?.package;
  final items = package?.manifest?.items ?? const <EpubManifestItem>[];
  final cues = <MediaOverlayCue>[];
  final resources = epubOverlayResources(book);
  final chaptersByPath = <String, List<(int, EpubChapterRef)>>{};
  for (final entry in chapters.indexed) {
    final name =
        entry.$2.epubTextContentFileRef?.fileName ??
        entry.$2.contentFileName ??
        '';
    (chaptersByPath[normalizeEpubPath(name)] ??= []).add(entry);
  }
  final visited = <String>{};
  for (final spine in package?.spine?.items ?? const <EpubSpineItemRef>[]) {
    final content = items.where((item) => item.id == spine.idRef).firstOrNull;
    final overlayId = content?.mediaOverlay;
    if (overlayId == null || overlayId.isEmpty) continue;
    final overlay = items.where((item) => item.id == overlayId).toList();
    if (overlay.length != 1 ||
        overlay.single.mediaType != 'application/smil+xml' ||
        overlay.single.href == null) {
      throw const FormatException(
        'Missing or ambiguous Media Overlay manifest item',
      );
    }
    final source = _localResource('package.opf', overlay.single.href!);
    if (!visited.add(source)) continue;
    final file = resources[source];
    if (file == null) {
      throw const FormatException('Missing SMIL package resource');
    }
    final clips = parseSmilClips(source, utf8.decode(await file.read()));
    for (final clip in clips) {
      final chapterEntries =
          chaptersByPath[clip.textResource] ?? const <(int, EpubChapterRef)>[];
      final chapter =
          chapterEntries
              .where((entry) => entry.$2.anchor == clip.anchor)
              .firstOrNull ??
          chapterEntries
              .where((entry) => entry.$2.anchor?.isNotEmpty != true)
              .firstOrNull ??
          chapterEntries.firstOrNull;
      if (chapter == null) {
        throw const FormatException(
          'Media Overlay text is outside the readable chapters',
        );
      }
      final resolved = await resolve(
        FlowLinkTarget(chapterIndex: chapter.$1, anchor: clip.anchor),
      );
      if (resolved?.locator.textRange == null) {
        throw const FormatException(
          'Media Overlay text anchor is missing or ambiguous',
        );
      }
      final audio = resources[clip.audioResource];
      if (audio == null || audio.mediaType?.startsWith('audio/') != true) {
        throw const FormatException('Media Overlay audio resource missing');
      }
      cues.add(
        MediaOverlayCue(
          audioResource: clip.audioResource,
          begin: clip.begin,
          end: clip.end,
          locator: resolved!.locator,
          text: resolved.text ?? '',
        ),
      );
    }
  }
  return cues.isEmpty
      ? null
      : MediaOverlayPlan(revision: revision, cues: List.unmodifiable(cues));
}

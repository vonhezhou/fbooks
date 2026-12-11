import 'package:fbooks/application/opds/opds_url_credentials.dart';

import 'dart:io';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/library/presentation/default_cover_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Renders a publication's generated local, remote, or built-in cover.
class PublicationCover extends StatelessWidget {
  const PublicationCover({
    super.key,
    required this.publication,
    this.width,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
  });

  final Publication publication;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: _coverFor(_coverLocations()),
      ),
    );
  }

  List<Uri> _coverLocations() {
    // 旧版 TXT 的托管封面全是彩色占位图，文件名已被替换为 UUID。
    final legacyTextCovers = publication.format == PublicationFormat.text
        ? publication.assets
              .where((asset) => asset.kind == PublicationAssetKind.coverImage)
              .map((asset) => asset.location)
              .toSet()
        : const <Uri>{};
    final preferred = publication.coverUri;
    final locations = <Uri>{
      if (preferred != null &&
          !legacyTextCovers.contains(preferred) &&
          publication.assets.any(
            (asset) =>
                asset.kind == PublicationAssetKind.coverImage &&
                asset.location == preferred,
          ))
        preferred,

      ...publication.assets
          .where(
            (asset) =>
                asset.kind == PublicationAssetKind.coverImage &&
                !legacyTextCovers.contains(asset.location),
          )
          .map((asset) => asset.location),
    };
    final coverUri = publication.coverUri;
    if (coverUri != null && !legacyTextCovers.contains(coverUri)) {
      locations.add(coverUri);
    }
    return locations.toList(growable: false);
  }

  Widget _coverFor(List<Uri> locations, [int index = 0]) {
    if (index >= locations.length) {
      return _fallback();
    }
    final location = locations[index];
    final svg =
        location.path.toLowerCase().endsWith('.svg') ||
        publication.assets.any(
          (asset) =>
              asset.location == location &&
              asset.mediaType?.split(';').first.trim().toLowerCase() ==
                  'image/svg+xml',
        );
    if (location.scheme == 'file' && svg) {
      return _LocalSvgCover(
        location: location,
        fallback: () => _coverFor(locations, index + 1),
      );
    }
    final endpoint = publication.source.endpoint;
    if (endpoint != null &&
        ['http', 'https'].contains(location.scheme) &&
        location.origin == endpoint.origin) {
      return _SourceCover(
        source: publication.source,
        location: location,
        fallback: () => _coverFor(locations, index + 1),
      );
    }
    final image = _imageFor(locations[index]);
    if (image == null) {
      return _coverFor(locations, index + 1);
    }
    return Image(
      image: image,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _coverFor(locations, index + 1),
    );
  }

  ImageProvider<Object>? _imageFor(Uri coverUri) => switch (coverUri.scheme) {
    'file' => FileImage(File.fromUri(coverUri)),
    'http' || 'https' => NetworkImage(coverUri.toString()),
    _ => null,
  };

  Widget _fallback() => Builder(builder: _fallbackFor);

  Widget _fallbackFor(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        DefaultCoverScope.assetOf(
          context,
          audio: publication.format == PublicationFormat.audio,
        ),
        fit: BoxFit.cover,
      ),
      // 使用统一画幅缩放题字，小缩略图与详情封面保持相同排版。
      ExcludeSemantics(
        child: FittedBox(
          child: SizedBox(
            width: 300,
            height: 400,
            child: Padding(
              padding: publication.format == PublicationFormat.audio
                  ? const EdgeInsets.fromLTRB(30, 60, 30, 220)
                  : const EdgeInsets.fromLTRB(30, 116, 30, 180),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: 240,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RichText(
                        text: TextSpan(
                          text: publication.title.trim(),
                          style: const TextStyle(
                            fontFamily: 'serif',
                            fontFamilyFallback: [
                              'Songti SC',
                              'Noto Serif CJK SC',
                            ],
                            fontSize: 28,
                            height: 1.35,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF292D2B),
                          ),
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (publication.authors.any(
                        (name) => name.trim().isNotEmpty,
                      ))
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: RichText(
                            text: TextSpan(
                              text: publication.authors
                                  .map((name) => name.trim())
                                  .where((name) => name.isNotEmpty)
                                  .join(' · '),
                              style: const TextStyle(
                                fontFamily: 'serif',
                                fontFamilyFallback: [
                                  'Songti SC',
                                  'Noto Serif CJK SC',
                                ],
                                fontSize: 12,
                                height: 1.5,
                                letterSpacing: 1,
                                color: Color(0xFF555B56),
                              ),
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _LocalSvgCover extends ConsumerWidget {
  const _LocalSvgCover({required this.location, required this.fallback});
  final Uri location;
  final Widget Function() fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(localSvgImageProvider(location))
      .when(
        data: (image) => SvgPicture.memory(
          image.bytes,
          fit: BoxFit.cover,
          theme: SvgTheme(
            currentColor:
                DefaultTextStyle.of(context).style.color ?? Colors.black,
          ),
          errorBuilder: (_, _, _) => fallback(),
        ),
        loading: fallback,
        error: (_, _) => fallback(),
      );
}

class _SourceCover extends ConsumerWidget {
  const _SourceCover({
    required this.source,
    required this.location,
    required this.fallback,
  });
  final LibrarySource source;
  final Uri location;
  final Widget Function() fallback;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (source.kind == LibrarySourceKind.kavita) {
      return ref
          .watch(kavitaCoverBytesProvider((source: source, location: location)))
          .when(
            data: (bytes) => Image.memory(
              bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback(),
            ),
            loading: fallback,
            error: (_, _) => fallback(),
          );
    }
    if (source.kind == LibrarySourceKind.opds &&
        location.toString().contains(OpdsUrlCredentials.marker)) {
      return ref
          .watch(opdsCoverBytesProvider((source: source, location: location)))
          .when(
            data: (bytes) => Image.memory(
              bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback(),
            ),
            loading: fallback,
            error: (_, _) => fallback(),
          );
    }
    return ref
        .watch(sourceCoverHeadersProvider(source))
        .when(
          data: (headers) => Image.network(
            location.toString(),
            headers: headers,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback(),
          ),
          loading: fallback,
          error: (_, _) => fallback(),
        );
  }
}

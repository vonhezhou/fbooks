import 'dart:io';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/gen/assets.gen.dart';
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
    final locations = <Uri>{
      ...publication.assets
          .where((asset) => asset.kind == PublicationAssetKind.coverImage)
          .map((asset) => asset.location),
    };
    final coverUri = publication.coverUri;
    if (coverUri != null) {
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

  Widget _fallback() => Assets.images.defaultBookCover.image(
    fit: BoxFit.cover,
    width: width,
    height: height,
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
  Widget build(BuildContext context, WidgetRef ref) => ref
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

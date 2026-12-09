import 'package:fbooks/application/library/publication_series.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/audio/audio_series.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:fbooks/features/library/presentation/publication_details_page.dart';
import 'package:fbooks/features/library/presentation/library_navigation.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AudioSeriesPage extends ConsumerWidget {
  const AudioSeriesPage({
    super.key,
    this.seriesKey,
    this.audioOnly = true,
    this.publicationIds,
  });
  final Set<String>? publicationIds;
  final bool audioOnly;
  final String? seriesKey;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ref
        .watch(libraryPublicationsProvider)
        .when(
          loading: () => Scaffold(
            appBar: fbooksAppBar(
              title: Text(audioOnly ? l10n.audioSeries : l10n.bookSeries),
            ),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: fbooksAppBar(
              title: Text(audioOnly ? l10n.audioSeries : l10n.bookSeries),
            ),
            body: Center(child: Text(l10n.unableToLoadLibrary('$error'))),
          ),
          data: (books) {
            final visible = publicationIds == null
                ? books
                : books.where((book) => publicationIds!.contains(book.id));
            final groups = audioOnly
                ? groupAudioSeries(visible)
                : groupPublicationSeries(visible);
            final selected = groups
                .where((g) => g.key == seriesKey)
                .firstOrNull;
            return Scaffold(
              appBar: fbooksAppBar(
                title: Text(
                  selected?.name ??
                      (seriesKey == ''
                          ? (audioOnly
                                ? l10n.audioStandalone
                                : l10n.booksWithoutSeries)
                          : (audioOnly ? l10n.audioSeries : l10n.bookSeries)),
                ),
              ),
              body: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: seriesKey == null
                    ? groups.length
                    : selected?.books.length ?? 0,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (seriesKey == null) {
                    final group = groups[index];
                    return Card(
                      child: ListTile(
                        key: ValueKey(('audio-series', group.key)),
                        leading: SizedBox(
                          width: 42,
                          height: 56,
                          child: PublicationCover(
                            publication: group.books.first,
                          ),
                        ),
                        title: Text(
                          group.name ??
                              (audioOnly
                                  ? l10n.audioStandalone
                                  : l10n.booksWithoutSeries),
                        ),
                        subtitle: Text(
                          audioOnly
                              ? l10n.audioBooksCount(group.books.length)
                              : l10n.seriesBooksCount(group.books.length),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => AudioSeriesPage(
                              seriesKey: group.key,
                              audioOnly: audioOnly,
                              publicationIds: publicationIds,
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  final book = selected!.books[index];
                  return _AudioSeriesBook(book: book);
                },
              ),
            );
          },
        );
  }
}

class _AudioSeriesBook extends ConsumerWidget {
  const _AudioSeriesBook({required this.book});
  final Publication book;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tracks = ref.watch(audioTracksProvider(book.id)).asData?.value;
    return Card(
      child: ListTile(
        key: ValueKey(('audio-series-book', book.id)),
        leading: SizedBox(
          width: 48,
          height: 64,
          child: PublicationCover(publication: book),
        ),
        title: Text(book.title),
        subtitle: Text(
          [
            if (book.seriesNumber?.isNotEmpty == true)
              '${l10n.metadataSeriesNumber} ${book.seriesNumber}',
            if (book.authors.isNotEmpty) book.authors.join(' · '),
            book.format == PublicationFormat.audio
                ? l10n.audioTitle
                : book.format.name.toUpperCase(),
            if (book.format == PublicationFormat.audio &&
                tracks != null &&
                tracks.isNotEmpty)
              l10n.audioTracksCount(tracks.length),
          ].join(' · '),
        ),
        trailing: IconButton(
          tooltip: l10n.publicationDetails,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PublicationDetailsPage(publication: book),
            ),
          ),
          icon: const Icon(Icons.info_outline),
        ),
        onTap: () => openLibraryPublication(context, ref, book),
      ),
    );
  }
}

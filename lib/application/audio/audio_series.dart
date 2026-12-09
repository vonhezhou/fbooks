import 'package:fbooks/application/library/publication_series.dart';
import 'package:fbooks/domain/publication/publication.dart';

typedef AudioSeries = PublicationSeries;

List<AudioSeries> groupAudioSeries(Iterable<Publication> publications) =>
    groupPublicationSeries(
      publications.where((book) => book.format == PublicationFormat.audio),
    );

int compareAudioSeriesBooks(Publication left, Publication right) =>
    compareSeriesBooks(left, right);

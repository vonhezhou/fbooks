import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';

String collectionLabel(BuildContext context, BookCollection collection) {
  if (collection.kind != BookCollectionKind.system) return collection.name;
  final l10n = AppLocalizations.of(context);
  return switch (collection.id) {
    SystemBookCollections.readLater => l10n.readLaterCollection,
    SystemBookCollections.favorites => l10n.favoritesCollection,
    SystemBookCollections.finished => l10n.finishedCollection,
    _ => collection.name,
  };
}

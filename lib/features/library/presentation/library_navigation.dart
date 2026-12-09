import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/reader/presentation/reader_workspace_page.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:flutter/material.dart';

void openLibraryPublication(
  BuildContext context,
  WidgetRef ref,
  Publication publication,
) {
  final book = catalogBookFromPublication(publication);
  if (book != null &&
      !book.canReadOnline &&
      !publication.assets.any((asset) => asset.kind.isReadableLocalFile)) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CatalogBookDetailsPage(book: book),
      ),
    );
    return;
  }
  openReaderWorkspace(context, publication);
}

class LibraryNavigationController extends Notifier<int> {
  @override
  int build() => 0;

  void showLibrary() => state++;
}

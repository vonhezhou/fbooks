import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/features/reader/presentation/reader_image.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class EpubOriginalImages extends StatefulWidget {
  const EpubOriginalImages({
    super.key,
    required this.source,
    required this.index,
  });

  final EpubChapterImages source;
  final int index;

  @override
  State<EpubOriginalImages> createState() => _EpubOriginalImagesState();
}

class _EpubOriginalImagesState extends State<EpubOriginalImages> {
  late int _index = widget.index;
  late Future<OriginalResource?> _image = widget.source.readImage(_index);
  int _reset = 0;

  void _show(int index) => setState(() {
    _index = index;
    _image = widget.source.readImage(index);
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final count = widget.source.imageCount;
    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text('${_index + 1} / $count'),
        actions: [
          IconButton(
            tooltip: strings.resetZoom,
            onPressed: () => setState(() => _reset++),
            icon: const Icon(Icons.center_focus_strong),
          ),
          if (count > 1) ...[
            IconButton(
              tooltip: strings.previous,
              onPressed: _index > 0 ? () => _show(_index - 1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: strings.next,
              onPressed: _index + 1 < count ? () => _show(_index + 1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<OriginalResource?>(
          key: ValueKey(_index),
          future: _image,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final data = snapshot.data;
            if (data == null) return Center(child: Text(strings.unavailable));
            return LayoutBuilder(
              builder: (_, constraints) => InteractiveViewer(
                key: ValueKey((constraints.biggest, _reset)),
                maxScale: 6,
                child: SizedBox.expand(
                  child: ReaderImage(
                    bytes: data.bytes,
                    mediaType: data.mimeType,
                    maxWidth: constraints.maxWidth * 2,
                    maxHeight: constraints.maxHeight * 2,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

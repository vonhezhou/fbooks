import 'package:fbooks/app/providers.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AudioBookPage extends ConsumerStatefulWidget {
  const AudioBookPage({
    super.key,
    required this.publicationId,
    required this.title,
  });
  final String publicationId;
  final String title;
  @override
  ConsumerState<AudioBookPage> createState() => _AudioBookPageState();
}

class _AudioBookPageState extends ConsumerState<AudioBookPage> {
  late Future<void> _preparation = _prepare();
  Future<void> _prepare() async {
    await ref
        .read(audioPublicationTracksProvider)
        .prepare(widget.publicationId);
    await ref
        .read(audioControllerProvider)
        .preparePublication(widget.publicationId);
  }

  void _retry() => setState(() => _preparation = _prepare());
  Future<void> _repair() async {
    try {
      final picker = ref.read(localPublicationPickerProvider);
      final book = await ref
          .read(publicationRepositoryProvider)
          .findById(widget.publicationId);
      if (book == null) return;
      final replacement = await picker.pickReplacement(book.format);
      if (replacement == null) return;
      await ref
          .read(localPublicationRepairerProvider)
          .repair(
            publicationId: widget.publicationId,
            replacement: replacement,
          );
      if (mounted) _retry();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).unableToRepairFile('$error'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: ReaderToolbar(title: widget.title),
      body: FutureBuilder<void>(
        future: _preparation,
        builder: (context, snapshot) => Column(
          children: [
            if (snapshot.connectionState != ConnectionState.done)
              const LinearProgressIndicator(),
            if (snapshot.hasError)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text('${l10n.audioFailed}\n${snapshot.error}'),
                    Wrap(
                      spacing: 12,
                      children: [
                        TextButton(onPressed: _retry, child: Text(l10n.retry)),
                        TextButton(
                          onPressed: _repair,
                          child: Text(l10n.repairLocalFile),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            Expanded(
              child: AudioPlayerPanel(
                publicationId: widget.publicationId,
                title: widget.title,
                embedded: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 独立 macOS 宿主：正式文件平台接口和字体仓储，不注入目录／文件选择结果。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/app/window/window_controller.dart';
import 'package:fbooks/application/library/publication_file_actions.dart';
import 'package:fbooks/data/fonts/local_reader_font_repository.dart';
import 'package:fbooks/data/library/local_publication_file_exporter.dart';
import 'package:fbooks/data/library/platform_publication_file_actions.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'epub_native_probe_paths.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 独立宿主在整个进程中保留语义树，原生驱动不依赖窗口坐标。
  WidgetsBinding.instance.ensureSemantics();
  final root = Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      'desktop-files-native-20261127-01',
    ),
  );
  await root.create(recursive: true);
  await initializeDesktopWindow();
  runApp(
    MaterialApp(theme: buildFbooksTheme(Brightness.light), home: _Probe(root)),
  );
}

class _Probe extends StatefulWidget {
  const _Probe(this.root);
  final Directory root;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  final _platform = PlatformPublicationFileActions();
  late final _exporter = LocalPublicationFileExporter(
    directory: () async => Directory('${widget.root.path}/exports'),
  );
  late final _fonts = LocalReaderFontRepository(
    directory: () async => Directory('${widget.root.path}/fonts'),
  );
  final _events = <Map<String, Object?>>[];
  final _errors = <String>[];
  late Publication _book;
  String? _family;
  var _ready = false;
  var _busy = false;
  List<String> _fontsAtEntry = [];

  @override
  void initState() {
    super.initState();
    FlutterError.onError = (details) =>
        _errors.add(details.exceptionAsString());
    HardwareKeyboard.instance.addHandler(_handleKey);
    _initialize();
  }

  bool _handleKey(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is! KeyDownEvent ||
        !keyboard.isControlPressed ||
        !keyboard.isAltPressed) {
      return false;
    }
    final kind = switch (event.logicalKey) {
      LogicalKeyboardKey.keyE => 'export',
      LogicalKeyboardKey.keyR => 'reveal',
      LogicalKeyboardKey.keyF => 'font',
      _ => null,
    };
    if (kind == null) return false;
    _act(kind);
    return true;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    super.dispose();
  }

  Future<void> _initialize() async {
    final source = File('${widget.root.path}/source, with spaces.txt');
    if (!await source.exists()) {
      await source.writeAsString(
        'Fbooks isolated native file acceptance 20261127.\n目录确认与原件保护。\n',
      );
    }
    _book = Publication(
      id: 'synthetic-book',
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Acceptance',
      ),
      title: 'Native export acceptance',
      format: PublicationFormat.text,
      assets: [
        PublicationAsset(
          id: 'source',
          publicationId: 'synthetic-book',
          kind: PublicationAssetKind.managedFile,
          location: source.uri,
        ),
      ],
    );
    final fonts = (await _fonts.load())
        .where((font) => font.id.length == 64)
        .toList();
    _fontsAtEntry = fonts.map((font) => font.id).toList();
    if (fonts.isNotEmpty) _family = fonts.first.family;
    setState(() => _ready = true);
    await _write();
  }

  Future<void> _write() async {
    final fonts = (await _fonts.load()).where((font) => font.id.length == 64);
    final source = File.fromUri(_book.assets.single.location);
    final state = {
      'pid': pid,
      'ready': _ready,
      'busy': _busy,
      'source': source.path,
      'sourceSha256': (await sha256.bind(source.openRead()).first).toString(),
      'fontsAtEntry': _fontsAtEntry,
      'fonts': [
        for (final font in fonts)
          {'id': font.id, 'name': font.name, 'available': font.available},
      ],
      'events': _events,
      'frameworkErrors': _errors,
    };
    final staged = File('${widget.root.path}/state.tmp');
    staged.writeAsStringSync(jsonEncode(state));
    staged.renameSync('${widget.root.path}/state.json');
  }

  Future<void> _act(String kind) async {
    if (_busy || !_ready) return;
    setState(() => _busy = true);
    try {
      if (kind == 'export') {
        final prepared = await _exporter.prepare(
          _book,
          [],
          PublicationExportKind.book,
        );
        try {
          final selected = await _platform.saveCopy(prepared);
          _events.add({'kind': kind, 'selected': selected});
        } finally {
          await prepared.release();
        }
      } else if (kind == 'reveal') {
        final resolved = await _exporter.resolveForReveal(_book, []);
        await _platform.reveal(resolved);
        _events.add({
          'kind': kind,
          'location': resolved.toFilePath(),
          'selected': true,
        });
      } else {
        final font = await _fonts.pickAndImport();
        _family = font?.family ?? _family;
        _events.add({'kind': kind, 'id': font?.id, 'selected': font != null});
      }
    } catch (error) {
      _events.add({'kind': kind, 'errorType': error.runtimeType.toString()});
    } finally {
      if (mounted) setState(() => _busy = false);
      await _write();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Isolated native file acceptance')),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            onPressed: !_ready || _busy ? null : () => _act('export'),
            child: const Text('Export copy'),
          ),
          FilledButton(
            onPressed: !_ready || _busy ? null : () => _act('reveal'),
            child: const Text('Reveal source'),
          ),
          FilledButton(
            onPressed: !_ready || _busy ? null : () => _act('font'),
            child: const Text('Import font'),
          ),
          Text(
            'Imported font preview: Fbooks 20261127',
            style: TextStyle(fontFamily: _family),
          ),
        ],
      ),
    ),
  );
}

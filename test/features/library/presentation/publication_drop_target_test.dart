import 'dart:async';

import 'package:flutter/services.dart';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/features/library/presentation/publication_drop_target.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'desktop drop forwards access metadata and stops behind other routes or while busy',
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final enabled = ValueNotifier(true);
      addTearDown(enabled.dispose);
      final received = <List<LocalPublicationDrop>>[];
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder: (_, value, _) => PublicationDropTarget(
              enabled: value,
              onDrop: received.add,
              child: const Scaffold(body: Text('Library')),
            ),
          ),
        ),
      );
      DropTarget target() => tester.widget<DropTarget>(
        find.byType(DropTarget, skipOffstage: false),
      );
      final hover = DropEventDetails(
        localPosition: Offset.zero,
        globalPosition: Offset.zero,
      );
      target().onDragEntered!(hover);
      await tester.pump();
      expect(
        find.text('Drop book files or a document folder to import'),
        findsOneWidget,
      );
      final bookmark = Uint8List.fromList([1, 2]);
      final details = DropDoneDetails(
        files: [DropItemFile('/tmp/book.txt', extraAppleBookmark: bookmark)],
        localPosition: Offset.zero,
        globalPosition: Offset.zero,
      );
      target().onDragDone!(details);
      await tester.pump();
      expect(received.single.single.location, Uri.file('/tmp/book.txt'));
      expect(received.single.single.appleBookmark, bookmark);
      expect(
        find.text('Drop book files or a document folder to import'),
        findsNothing,
      );
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        // 插件单例只初始化一次，真实通道分发在首个变体中验证。
        final entered = Completer<void>();
        tester.binding.channelBuffers.push(
          'desktop_drop',
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('entered', [10.0, 10.0]),
          ),
          (_) => entered.complete(),
        );
        await entered.future;
      } else {
        target().onDragEntered!(hover);
      }
      await tester.pump();
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Reader')),
        ),
      );
      await tester.pumpAndSettle();
      expect(target().enable, false);
      target().onDragDone!(details);
      expect(received, hasLength(1));
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(target().enable, true);
      expect(
        find.text('Drop book files or a document folder to import'),
        findsNothing,
      );
      enabled.value = false;
      await tester.pump();
      expect(target().enable, false);
      target().onDragDone!(details);
      expect(received, hasLength(1));
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    }),
  );
}

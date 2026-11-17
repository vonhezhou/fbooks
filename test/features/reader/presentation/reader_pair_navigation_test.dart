import 'dart:async';

import 'package:fbooks/features/reader/presentation/reader_pane_scope.dart';
import 'package:flutter/material.dart';
import 'package:fbooks/features/reader/presentation/reader_pair_navigation.dart';
import 'package:flutter_test/flutter_test.dart';

class _Follower extends StatefulWidget {
  const _Follower(this.pending, this.applied);
  final Future<void> pending;
  final List<double> applied;
  @override
  State<_Follower> createState() => _FollowerState();
}

class _FollowerState extends State<_Follower>
    with ReaderPairNavigationState<_Follower> {
  @override
  Future<void> goToPairedPosition(
    double progression,
    bool Function() isCurrent,
  ) async {
    await widget.pending;
    if (isCurrent()) widget.applied.add(progression);
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  testWidgets('pending follower work is cancelled after focus transfer', (
    tester,
  ) async {
    final navigation = ReaderPairNavigation('first');
    addTearDown(navigation.dispose);
    final pending = Completer<void>();
    final applied = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ReaderPaneScope(
          active: false,
          paired: true,
          onClose: () {},
          onOpenCompanion: null,
          publicationId: 'second',
          navigation: navigation,
          child: _Follower(pending.future, applied),
        ),
      ),
    );
    navigation.report('first', .2);
    navigation.toggle();
    await tester.pump(const Duration(milliseconds: 100));
    navigation.report('first', .5);
    navigation.activate('second');
    pending.complete();
    await tester.pump();
    expect(applied, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  test('linking starts from the active pane and ignores follower updates', () {
    final navigation = ReaderPairNavigation('first');
    addTearDown(navigation.dispose);
    navigation.report('first', .2);
    navigation.report('second', .7);
    expect(navigation.position, isNull);
    navigation.toggle();
    final initial = navigation.position!;
    expect(initial.source, 'first');
    expect(initial.progression, .2);
    expect(navigation.accepts(initial, 'second'), isTrue);
    expect(navigation.accepts(initial, 'first'), isFalse);
    navigation.report('second', .25);
    expect(navigation.position, same(initial));
    navigation.report('first', .3);
    expect(navigation.accepts(initial, 'second'), isFalse);
    expect(navigation.position!.progression, .3);
  });

  test('focus transfer and disabling cancel pending follower requests', () {
    final navigation = ReaderPairNavigation('first');
    addTearDown(navigation.dispose);
    navigation.report('first', .4);
    navigation.toggle();
    final pending = navigation.position!;
    navigation.activate('second');
    expect(navigation.accepts(pending, 'second'), isFalse);
    navigation.report('first', .8);
    expect(navigation.position, isNull);
    navigation.report('second', .6);
    final next = navigation.position!;
    expect(navigation.accepts(next, 'first'), isTrue);
    navigation.toggle();
    expect(navigation.accepts(next, 'first'), isFalse);
    navigation.report('second', .7);
    navigation.toggle();
    expect(navigation.position!.progression, .7);
  });

  test('invalid progress is ignored and finite progress is clamped', () {
    final navigation = ReaderPairNavigation('first');
    addTearDown(navigation.dispose);
    navigation.toggle();
    navigation.report('first', double.nan);
    navigation.report('first', double.infinity);
    expect(navigation.position, isNull);
    navigation.report('first', -1);
    expect(navigation.position!.progression, 0);
    navigation.report('first', 2);
    expect(navigation.position!.progression, 1);
  });
}

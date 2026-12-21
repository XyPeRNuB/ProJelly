import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plezy/jellylab/jellylab_home.dart';
import 'package:plezy/jellylab/jellylab_spot.dart';
import 'package:plezy/media/media_kind.dart';
import 'package:plezy/theme/mono_theme.dart';

import '../test_helpers/media_items.dart';

List<JellyLabSpot> _spots(int n) => [
  for (var i = 0; i < n; i++)
    JellyLabSpot(
      item: testMediaItem(id: 'i$i', kind: MediaKind.show, title: 'Title $i', year: 2020 + i),
      added: DateTime.now(),
    ),
];

Future<void> _pump(WidgetTester tester, {required double width, int count = 3}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: monoTheme(MonoPalette.jellylab),
      home: Scaffold(
        // A side rail like the desktop app's, so the wheel is not at x = 0.
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 64),
            Expanded(
              child: JellyLabSpotlight(spots: _spots(count), clientFor: (_) => null),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 900));
}

int _current(WidgetTester tester) => (tester.state(find.byType(JellyLabSpotlight)) as dynamic).currentIndex as int;

/// Where a card is drawn on screen (after its 3D turn).
Rect _cardRect(WidgetTester tester, String id) =>
    tester.getRect(find.descendant(of: find.byKey(ValueKey(id)), matching: find.byType(Opacity)).first);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 800));
}

void main() {
  for (final width in [1936.0, 1400.0, 700.0]) {
    group('at ${width.toInt()} px', () {
      testWidgets('clicking the visible part of a side card brings it to the front', (tester) async {
        await _pump(tester, width: width);
        expect(_current(tester), 0);

        // Right neighbour (title 1): click its outer half, clear of the centre card.
        final centre = _cardRect(tester, 'i0');
        final right = _cardRect(tester, 'i1');
        expect(right.right, greaterThan(centre.right), reason: 'right card shows past the centre card');
        await tester.tapAt(Offset((centre.right + math.min(right.right, width)) / 2, right.center.dy));
        await _settle(tester);
        expect(_current(tester), 1);

        // Now title 0 is the left neighbour: click it.
        final centre2 = _cardRect(tester, 'i1');
        final left = _cardRect(tester, 'i0');
        expect(left.left, lessThan(centre2.left));
        await tester.tapAt(Offset((math.max(left.left, 64) + centre2.left) / 2, left.center.dy));
        await _settle(tester);
        expect(_current(tester), 0);

        // And the other way round: title 2 sits on the left of title 0.
        final centre3 = _cardRect(tester, 'i0');
        final left3 = _cardRect(tester, 'i2');
        await tester.tapAt(Offset((math.max(left3.left, 64) + centre3.left) / 2, left3.center.dy));
        await _settle(tester);
        expect(_current(tester), 2);
      });

      testWidgets('dots and dragging turn the wheel', (tester) async {
        await _pump(tester, width: width, count: 5);
        final dots = find.byWidgetPredicate((w) => w is GestureDetector && w.child is AnimatedContainer);
        // Dots are the last five such detectors (buttons use MouseRegion first).
        await tester.tap(dots.at(dots.evaluate().length - 2));
        await _settle(tester);
        expect(_current(tester), 3);

        // A slow drag of about one card step moves one title...
        final unit = _cardRect(tester, 'i3').width * (width <= 800 ? 0.78 : 0.66);
        await tester.timedDragFrom(_cardRect(tester, 'i3').center, Offset(-unit * 0.8, 0), const Duration(seconds: 1));
        await _settle(tester);
        expect(_current(tester), 4);
        // ...and dragging the other way comes back.
        await tester.timedDragFrom(_cardRect(tester, 'i4').center, Offset(unit * 0.8, 0), const Duration(seconds: 1));
        await _settle(tester);
        expect(_current(tester), 3);
        // A quick flick spins past more than one.
        await tester.flingFrom(_cardRect(tester, 'i3').center, Offset(-unit * 0.5, 0), 3000);
        await _settle(tester);
        expect(_current(tester), isNot(anyOf(3, 4)));
      });

      if (width > 800) {
        testWidgets('the arrow buttons turn the wheel', (tester) async {
          await _pump(tester, width: width);
          final arrows = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Arrow');
          expect(arrows, findsNWidgets(2));
          await tester.tap(arrows.last);
          await _settle(tester);
          expect(_current(tester), 1);
          await tester.tap(arrows.first);
          await _settle(tester);
          await tester.tap(arrows.first);
          await _settle(tester);
          expect(_current(tester), 2);
        });
      }
    });
  }
}

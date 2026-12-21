import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plezy/jellylab/jellylab_home.dart';
import 'package:plezy/jellylab/jellylab_spot.dart';
import 'package:plezy/media/media_kind.dart';
import 'package:plezy/theme/mono_theme.dart';

import '../test_helpers/media_items.dart';

Future<void> _loadInter() async {
  final loader = FontLoader('Inter');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
    final bytes = File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

void main() {
  testWidgets('Spotlight wheel renders like the web theme', (tester) async {
    await _loadInter();
    tester.view.physicalSize = const Size(1940, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final spots = [
      for (final (i, t) in ['Blue Box', 'The Eminence in Shadow', 'Black Clover'].indexed)
        JellyLabSpot(
          item: testMediaItem(
            id: 'i$i',
            kind: MediaKind.show,
            title: t,
            year: 2022 + i,
            contentRating: 'TV-14',
            childCount: i + 1,
            rating: 7.9 + i * 0.1,
            genres: const ['Animation', 'Comedy'],
            summary:
                'Shadowbrokers are those who go unnoticed, posing as unremarkable people, when in truth they '
                'control everything from behind the scenes. A long summary that wraps over a few lines.',
          ),
          added: DateTime.now().subtract(Duration(days: i)),
          newEpisodes: i == 1,
        ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: monoTheme(MonoPalette.jellylab),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: JellyLabSpotlight(spots: spots, clientFor: (_) => null),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(find.byType(JellyLabSpotlight), matchesGoldenFile('spotlight.png'));
  });
}

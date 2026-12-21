import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plezy/theme/mono_theme.dart';

Future<void> _loadInter() async {
  final loader = FontLoader('Inter');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    loader.addFont(Future.value(ByteData.view(File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync().buffer)));
  }
  await loader.load();
}

void main() {
  testWidgets('floating labels sit inside the filled box', (tester) async {
    await _loadInter();
    tester.view.physicalSize = const Size(420, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final focus = FocusNode();
    await tester.pumpWidget(
      MaterialApp(
        theme: monoTheme(MonoPalette.jellylab),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                TextField(
                  controller: TextEditingController(text: 'http://192.168.1.26:8096/jellyfin'),
                  decoration: const InputDecoration(labelText: 'Server URLs', prefixIcon: Icon(Icons.link)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: TextEditingController(text: 'admeme'),
                  decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.person)),
                ),
                const SizedBox(height: 16),
                TextField(
                  focusNode: focus,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock)),
                ),
                const SizedBox(height: 16),
                const TextField(decoration: InputDecoration(labelText: 'Empty field')),
              ],
            ),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    // Every label's top is inside its field's box.
    for (final label in ['Server URLs', 'Username', 'Password']) {
      final labelRect = tester.getRect(find.text(label));
      final box = tester.getRect(
        find.ancestor(of: find.text(label), matching: find.byType(InputDecorator)).first,
      );
      expect(labelRect.top, greaterThanOrEqualTo(box.top + 2), reason: label);
    }
    await expectLater(find.byType(Scaffold), matchesGoldenFile('text_fields.png'));
  });
}

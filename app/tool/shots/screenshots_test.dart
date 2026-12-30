// Renders the real app to PNGs for the README.
// Run: flutter test tool/shots/screenshots_test.dart --update-goldens
// Lives outside test/ so `flutter test` never picks it up.
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genui_lab/main.dart';
import 'package:material_ui/material_ui.dart';

/// Flutter's test font draws every glyph as a filled box, and `google_fonts`
/// tries the network and then hands back a family the test can't resolve — so
/// load real bytes under the families the toolkit asks for.
Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) return;

  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    var added = 0;
    for (final name in files) {
      final file = File('${dir.path}/$name');
      if (!file.existsSync()) continue;
      loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      added++;
    }
    if (added > 0) await loader.load();
  }

  await load('Roboto', [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
  ]);
  // ponytail: Roboto stands in for RobotoMono — the chat has no code spans, and
  // a wrong glyph beats a tofu box in a README image.
  await load('RobotoMono', ['Roboto-Regular.ttf']);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
  GoogleFonts.config.allowRuntimeFetching = false;
}

void main() {
  testWidgets('screenshots', (tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(1170, 2532); // iPhone 15 @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: GenUiLabApp()));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots/01-assistant.png'),
    );

    await tester.tap(find.text('Surface'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots/02-surface.png'),
    );
  });
}

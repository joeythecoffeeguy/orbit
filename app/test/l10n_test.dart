import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/l10n/l10n.dart';
import 'package:orbit/ui/locale_store.dart';
import 'package:orbit/vault/recovery_phrase.dart';

import 'ui_harness.dart';

Map<String, dynamic> _arb(String locale) {
  final file = File('lib/l10n/app_$locale.arb');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

Set<String> _placeholders(String message) {
  final pattern = RegExp(r'\{([a-zA-Z][a-zA-Z0-9_]*)(?:,|\})');
  return {for (final match in pattern.allMatches(message)) match.group(1)!};
}

void main() {
  test('ARB files keep matching keys, placeholders, and non-empty values', () {
    final en = _arb('en');
    final es = _arb('es');
    final hi = _arb('hi');
    final enKeys = en.keys.where((key) => !key.startsWith('@')).toSet();
    final esKeys = es.keys.where((key) => !key.startsWith('@')).toSet();
    final hiKeys = hi.keys.where((key) => !key.startsWith('@')).toSet();

    expect(enKeys, isNotEmpty);
    expect(esKeys, enKeys);
    expect(hiKeys, enKeys);

    for (final key in enKeys) {
      final enText = en[key] as String;
      final esText = es[key] as String;
      final hiText = hi[key] as String;
      expect(enText.trim(), isNotEmpty, reason: 'en $key');
      expect(esText.trim(), isNotEmpty, reason: 'es $key');
      expect(hiText.trim(), isNotEmpty, reason: 'hi $key');

      final expected = _placeholders(enText);
      expect(_placeholders(esText), expected, reason: 'es placeholders $key');
      expect(_placeholders(hiText), expected, reason: 'hi placeholders $key');

      final metadata = en['@$key'];
      if (metadata is Map<String, dynamic>) {
        final placeholders =
            (metadata['placeholders'] as Map<String, dynamic>?)?.keys.toSet();
        if (placeholders != null) {
          expect(placeholders, expected, reason: 'metadata $key');
        }
      }
    }
  });

  test('recovery phrase words stay English BIP39 in every locale', () {
    final phrase = encodePhrase(Uint8List(32));
    expect(
      phrase,
      '${List.filled(23, 'abandon').join(' ')} art',
    );
    expect(decodePhrase(phrase), Uint8List(32));
  });

  test('locale resolution matches supported languages and falls back to en',
      () {
    const supported = AppLocalizations.supportedLocales;
    expect(resolveAppLocale(null, supported), const Locale('en'));
    expect(resolveAppLocale(const Locale('es'), supported), const Locale('es'));
    expect(resolveAppLocale(const Locale('hi', 'IN'), supported),
        const Locale('hi'));
    expect(resolveAppLocale(const Locale('fr'), supported), const Locale('en'));
    expect(resolveAppLocale(const Locale('en', 'GB'), supported),
        const Locale('en'));
  });

  testWidgets('bare MaterialApp falls back to English strings', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Text(context.l10n.tabLibrary),
          ),
        ),
      ),
    );
    expect(find.text('Library'), findsOneWidget);
  });

  testWidgets('settings switches the app between Spanish, Hindi, and English',
      (tester) async {
    final app = await startUi(tester);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-language-nav')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('language-system')), findsOneWidget);
    expect(find.byKey(const ValueKey('language-en')), findsOneWidget);
    expect(find.byKey(const ValueKey('language-es')), findsOneWidget);
    expect(find.byKey(const ValueKey('language-hi')), findsOneWidget);
    expect(await LocaleStore(app.db).load(), localeSystem);

    await tester.tap(find.byKey(const ValueKey('language-es')));
    await tester.pumpAndSettle();
    expect(await LocaleStore(app.db).load(), 'es');
    expect(find.text('Idioma'), findsOneWidget);
    expect(find.text('Español'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('language-hi')));
    await tester.pumpAndSettle();
    expect(await LocaleStore(app.db).load(), 'hi');
    expect(find.text('भाषा'), findsOneWidget);
    expect(find.text('हिन्दी'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('language-system')));
    await tester.pumpAndSettle();
    expect(await LocaleStore(app.db).load(), localeSystem);
    expect(find.text('Language'), findsOneWidget);
    await stopUi(tester);
  });
}

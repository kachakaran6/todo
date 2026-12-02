import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/core/theme/app_theme.dart';
import 'package:orbit_todo/core/theme/app_tokens.dart';
import 'package:orbit_todo/features/settings/application/preferences_provider.dart';
import 'package:orbit_todo/features/settings/presentation/screens/design_gallery_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('DesignGalleryScreen renders in light and dark without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    for (final dark in [false, true]) {
      for (final accent in AppAccent.values) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: MaterialApp(
              theme: buildTheme(dark: dark, accent: accent),
              home: const DesignGalleryScreen(),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Design gallery'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });
}

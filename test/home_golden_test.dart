/// Renders HomeScreen at phone size to verify the hero, and the Interactive
/// preview stat cards (StatBlock text fitting) after the fixes:
///   flutter test test/home_golden_test.dart --update-goldens
///
/// Note: the FAQ ExpansionTile ListTile sits inside a DecoratedBox, which
/// triggers a DEBUG-ONLY framework warning ("ListTile background color or
/// ink splashes may be invisible") — cosmetic, ripple-only, pre-existing.
/// The test filters that specific warning so the golden still renders.
import 'package:derma_checker_bd/providers/providers.dart';
import 'package:derma_checker_bd/screens/home/home_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuth extends AuthController {
  @override
  AuthState build() => const AuthState(
        token: 'test-token',
        bootstrapped: true,
      );
}

void main() {
  testWidgets('home renders interactive preview at phone size',
      (tester) async {
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.toString().contains('ListTile background color')) {
        return; // known debug-only cosmetic warning (FAQ ripple)
      }
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);

    // Tall viewport so the whole scroll content lays out at once.
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(_FakeAuth.new)],
        child: const MaterialApp(
          home: Scaffold(body: HomeScreen()),
        ),
      ),
    );
    // The carousel animates continuously — pump fixed durations instead
    // of pumpAndSettle (which would never settle).
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Scroll the Interactive preview's stat row into view and capture it.
    await tester.scrollUntilVisible(
      find.text('87/100'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(HomeScreen),
      matchesGoldenFile('goldens/home_preview.png'),
    );
  });

  testWidgets('capabilities cards render equal-sized', (tester) async {
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.toString().contains('ListTile background color')) return;
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(_FakeAuth.new)],
        child: const MaterialApp(
          home: Scaffold(body: HomeScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.scrollUntilVisible(
      find.text('Built for responsible, transparent AI'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(HomeScreen),
      matchesGoldenFile('goldens/home_capabilities.png'),
    );
  });
}

/// Tests for the unified "Login Required" gate — the popup copy, the
/// auto-popup-on-entry behaviour, and the hand-over to real content once
/// signed in.
import 'package:derma_checker_bd/navigation/app_router.dart';
import 'package:derma_checker_bd/providers/providers.dart';
import 'package:derma_checker_bd/widgets/login_gate.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _GuestAuth extends AuthController {
  @override
  AuthState build() => const AuthState(bootstrapped: true);
}

class _AuthedAuth extends AuthController {
  @override
  AuthState build() =>
      const AuthState(token: 'test-token', bootstrapped: true);
}

Widget _app(Override authOverride) {
  final router = GoRouter(
    initialLocation: '/gated',
    routes: [
      GoRoute(
        path: '/gated',
        builder: (context, state) => const Scaffold(
          body: LoginGate(
            feature: 'your prediction history',
            child: Text('REAL CONTENT'),
          ),
        ),
      ),
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const Scaffold(body: Text('LOGIN PAGE')),
      ),
      GoRoute(
        path: Routes.signup,
        builder: (context, state) =>
            const Scaffold(body: Text('SIGNUP PAGE')),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      authOverride,
      // The gate itself never touches storage; keep boot pure.
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  // SessionStore is only touched by AuthController.bootstrap() which the
  // test controllers override — no plugin channel needed.
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('guest sees the exact Login Required popup with both actions',
      (tester) async {
    await tester.pumpWidget(_app(authProvider.overrideWith(_GuestAuth.new)));
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.text(kLoginRequiredTitle)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text(kLoginRequiredMessage)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Sign In')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Create Free Account')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Not now')),
      findsOneWidget,
    );
  });

  testWidgets('Sign In in the popup navigates to the login page',
      (tester) async {
    await tester.pumpWidget(_app(authProvider.overrideWith(_GuestAuth.new)));
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Sign In'),
    ));
    await tester.pumpAndSettle();

    expect(find.text('LOGIN PAGE'), findsOneWidget);
  });

  testWidgets('dismissing the popup leaves the professional gate panel, '
      'never a blank page', (tester) async {
    await tester.pumpWidget(_app(authProvider.overrideWith(_GuestAuth.new)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();

    expect(find.text(kLoginRequiredTitle), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('REAL CONTENT'), findsNothing);
  });

  testWidgets('signed-in users see the real content with no popup',
      (tester) async {
    await tester.pumpWidget(_app(authProvider.overrideWith(_AuthedAuth.new)));
    await tester.pump();

    expect(find.text('REAL CONTENT'), findsOneWidget);
    expect(find.text(kLoginRequiredTitle), findsNothing);
  });
}

// Silence the unused import warning: SessionStore documents why the auth
// override exists (tests never hit plugin channels).

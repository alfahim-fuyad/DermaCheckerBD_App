import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/i18n/app_i18n.dart';
import 'core/theme/app_theme.dart';
import 'navigation/app_router.dart';
import 'providers/providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: DermaCheckerBdApp()));
}

class DermaCheckerBdApp extends ConsumerStatefulWidget {
  const DermaCheckerBdApp({super.key});

  @override
  ConsumerState<DermaCheckerBdApp> createState() => _DermaCheckerBdAppState();
}

class _DermaCheckerBdAppState extends ConsumerState<DermaCheckerBdApp> {
  @override
  void initState() {
    super.initState();
    // Touch the client once so the auth controller wires its 401 handler
    // (session expiration → automatic logout).
    ref.read(apiClientProvider);
  }

  @override
  Widget build(BuildContext context) {
    return AppLangScope(
      child: MaterialApp.router(
        title: 'DermaCheckerBD',
        debugShowCheckedModeBanner: false,
        theme: buildDcTheme(),
        routerConfig: ref.watch(routerProvider),
      ),
    );
  }
}

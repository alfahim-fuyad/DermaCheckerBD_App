/// GoRouter configuration.
///
/// Shell route = the five-item fixed bottom navigation (Home, Analyze
/// (scan), History, Assistant (chatbot), Profile) shown throughout the main
/// app, plus the Material 3 hamburger drawer on every main screen.
/// Auth/onboarding screens hide the navigation bar.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/providers.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/chat/assistant_screen.dart';
import '../screens/core/about_privacy_screens.dart';
import '../screens/core/how_it_works_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/doctors/doctors_screen.dart';
import '../screens/education/education_screens.dart';
import '../screens/history/history_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/home/home_shell.dart';
import '../screens/multi_image/multi_image_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/photo_guide/photo_guide_screen.dart';
import '../screens/prediction/prediction_result_screen.dart';
import '../screens/prediction/scan_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/questionnaire/questionnaire_screen.dart';
import '../screens/reliability/reliability_screens.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/tracker/tracker_screens.dart';
import '../widgets/pdf_viewer_screen.dart';

/// Named route helper — screens navigate via context.go('/scan') etc.
class Routes {
  Routes._();

  static const splash = '/';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const signup = '/signup';
  static const forgotPassword = '/forgot-password';
  static const home = '/home';
  static const scan = '/scan';
  static const history = '/history';
  static const assistant = '/assistant';
  static const library = '/library';
  static const profile = '/profile';
  static const result = '/result/:referenceId';
  static const dashboard = '/dashboard';
  static const howItWorks = '/how-it-works';
  static const about = '/about';
  static const privacy = '/privacy';
  static const photoGuide = '/photo-guide';
  static const reliability = '/reliability';
  static const reliabilityDashboard = '/reliability/dashboard';
  static const multiImage = '/multi-image';
  static const tracker = '/tracker';
  static const trackerCreate = '/tracker/new';
  static String trackerDetail(String id) => '/tracker/$id';
  static const warningSigns = '/warning-signs';
  static const doctors = '/doctors';
  static const settings = '/settings';
  static String educationClass(String code) => '/library/$code';
  static String educationArticle(String slug) => '/library/article/$slug';
  static const pdfViewer = '/pdf-viewer';
}

final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: Routes.splash,
    redirect: (context, state) {
      final path = state.matchedLocation;
      final onAuthScreen = {
        Routes.splash,
        Routes.onboarding,
        Routes.login,
        Routes.signup,
        Routes.forgotPassword,
      }.contains(path);

      // Splash decides where to land once bootstrap completes.
      if (path == Routes.splash) return null;

      // After logout: push unauthenticated users back to login — except on
      // the Guest Mode public routes (scan / result / pdf viewer), which
      // signed-out users may keep using with temporary results.
      if (auth.bootstrapped &&
          !auth.isAuthed &&
          !onAuthScreen &&
          _requiresAuth(path)) {
        return Routes.login;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: Routes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.signup,
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: Routes.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),

      // Main app shell — five-item fixed bottom navigation.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.home,
              builder: (context, state) => const HomeScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.scan,
              builder: (context, state) => const ScanScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.history,
              builder: (context, state) => const HistoryScreen(),
            ),
          ]),
          // AI Skin Assistant — the chatbot as a proper navigation tab
          // (also reachable from the drawer).
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.assistant,
              builder: (context, state) => const AssistantScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.profile,
              builder: (context, state) => const ProfileScreen(),
            ),
          ]),
        ],
      ),

      GoRoute(
        path: Routes.result,
        builder: (context, state) => PredictionResultScreen(
          referenceId: state.pathParameters['referenceId'] ?? '',
        ),
      ),
      GoRoute(
        path: Routes.dashboard,
        builder: (context, state) => const DashboardScreen(),
      ),
      // Skin Health Library — moved out of the bottom bar (replaced by the
      // Assistant tab); still reachable from the drawer's Features submenu.
      GoRoute(
        path: Routes.library,
        builder: (context, state) => const EducationLibraryScreen(),
      ),
      GoRoute(
        path: Routes.howItWorks,
        builder: (context, state) => const HowItWorksScreen(),
      ),
      GoRoute(
        path: Routes.about,
        builder: (context, state) => const AboutScreen(),
      ),
      GoRoute(
        path: Routes.privacy,
        builder: (context, state) => const PrivacyScreen(),
      ),
      GoRoute(
        path: Routes.photoGuide,
        builder: (context, state) => const PhotoGuideScreen(),
      ),
      GoRoute(
        path: Routes.reliability,
        builder: (context, state) => const ReliabilityCheckScreen(),
      ),
      GoRoute(
        path: Routes.reliabilityDashboard,
        builder: (context, state) => const ReliabilityDashboardScreen(),
      ),
      GoRoute(
        path: Routes.multiImage,
        builder: (context, state) => const MultiImageScreen(),
      ),
      GoRoute(
        path: Routes.tracker,
        builder: (context, state) => const TrackerIndexScreen(),
      ),
      GoRoute(
        path: Routes.trackerCreate,
        builder: (context, state) => const TrackerCreateScreen(),
      ),
      GoRoute(
        path: '/tracker/:lesionId',
        builder: (context, state) => TrackerDetailScreen(
          lesionId: state.pathParameters['lesionId'] ?? '',
        ),
      ),
      GoRoute(
        path: Routes.warningSigns,
        builder: (context, state) => const QuestionnaireScreen(),
      ),
      GoRoute(
        path: Routes.doctors,
        builder: (context, state) => const DoctorsScreen(),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/library/article/:slug',
        builder: (context, state) => EducationArticleScreen(
          slug: state.pathParameters['slug'] ?? '',
        ),
      ),
      GoRoute(
        path: '/library/:code',
        builder: (context, state) => EducationClassScreen(
          code: state.pathParameters['code'] ?? '',
        ),
      ),
      GoRoute(
        path: Routes.pdfViewer,
        builder: (context, state) => PdfViewerScreen(
          title: (state.extra as Map?)?['title'] as String? ?? 'PDF report',
          filePath: (state.extra as Map?)?['path'] as String? ?? '',
        ),
      ),
    ],
  );
});

bool _requiresAuth(String path) {
  const public = [
    Routes.home,
    // Guest Mode: Skin Prediction + temporary Result + temporary PDF are
    // allowed for signed-out visitors (results are never saved).
    // NOTE: `/result/` is the literal prefix of the `/result/:referenceId`
    // pattern route (prefix matching is string-based).
    Routes.scan,
    '/result/',
    Routes.pdfViewer,
    Routes.assistant,
    Routes.library,
    Routes.howItWorks,
    Routes.about,
    Routes.privacy,
    Routes.doctors,
    Routes.warningSigns,
    Routes.photoGuide,
    Routes.reliability,
    Routes.reliabilityDashboard,
    Routes.multiImage,
    '/library/',
  ];
  if (public.any((p) => path.startsWith(p))) return false;
  // Saved-data features stay account-only: history (saved predictions),
  // tracker, profile (personal medical records), dashboard, settings.
  return true;
}

/// Small extension so screens can push the viewer with extra args.
extension PdfViewerX on BuildContext {
  void openPdf(String path, String title) {
    go(Routes.pdfViewer, extra: {'path': path, 'title': title});
  }
}

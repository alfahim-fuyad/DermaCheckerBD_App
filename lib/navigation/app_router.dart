/// GoRouter configuration.
///
/// Shell route = the five-item fixed bottom navigation (Home, Analyze
/// (scan), History, Assistant (chatbot), Profile) shown throughout the main
/// app, plus the Material 3 hamburger drawer on every main screen.
/// Auth/onboarding screens hide the navigation bar.
///
/// Auth guard: the account-only features (scan, reliability, reliability
/// dashboard, multi-image, tracker, history, profile — see
/// [_kProtectedRoutes]) show the LOGIN PAGE when a signed-out user opens
/// them; after signing in they return to the feature they tapped.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../providers/providers.dart';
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

/// Account-only routes — entering any of them while signed out shows the
/// login page. The user-facing feature list:
/// Skin Image Prediction (/scan), Prediction Reliability (/reliability),
/// Reliability Dashboard (/reliability/dashboard), Multi-Image Comparison
/// (/multi-image), Lesion Follow-up Tracker (/tracker…), Prediction
/// History (/history), Profile (/profile) — plus the flows that belong to
/// them (dashboard, settings, prediction results, PDF viewer).
const Set<String> _kProtectedRoutes = {
  Routes.scan,
  Routes.history,
  Routes.profile,
  Routes.reliability,
  Routes.reliabilityDashboard,
  Routes.multiImage,
  Routes.tracker,
  Routes.trackerCreate,
  Routes.dashboard,
  Routes.settings,
  Routes.pdfViewer,
};

bool _isProtectedLocation(GoRouterState state) {
  final matched = state.matchedLocation;
  if (_kProtectedRoutes.contains(matched)) return true;
  // Dynamic segments (matchedLocation is the pattern — check the real path).
  final path = state.uri.path;
  return path.startsWith('/result/') || path.startsWith('/tracker/');
}

final routerProvider = Provider<GoRouter>((ref) {
  // Auth-aware redirect: signed-out users who open a protected feature are
  // taken to the login page with `?from=<original location>`; after a
  // successful sign-in (or sign-up) they are brought straight back to the
  // feature they wanted. Public browsing (home, library, doctors, photo
  // guide, warning signs, assistant) stays open to everyone.
  final authListenable = ValueNotifier<AuthState>(ref.read(authProvider));
  ref.listen<AuthState>(authProvider, (_, next) => authListenable.value = next);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: Routes.splash,
    refreshListenable: authListenable,
    redirect: (context, state) {
      final auth = authListenable.value;
      // Splash owns the pre-bootstrap landing decision.
      if (!auth.bootstrapped) return null;
      if (auth.isAuthed) return null;
      if (!_isProtectedLocation(state)) return null;
      final from = Uri.encodeComponent(state.uri.toString());
      return '${Routes.login}?from=$from';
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
        builder: (context, state) => LoginScreen(
          returnTo: state.uri.queryParameters['from'],
        ),
      ),
      GoRoute(
        path: Routes.signup,
        builder: (context, state) => SignupScreen(
          returnTo: state.uri.queryParameters['from'],
        ),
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

/// Small extension so screens can open the viewer with extra args.
/// Uses `push` (not `go`) so the viewer sits ON TOP of the screen that
/// downloaded the report — the back button returns to it.
extension PdfViewerX on BuildContext {
  void openPdf(String path, String title) {
    push(Routes.pdfViewer, extra: {'path': path, 'title': title});
  }
}

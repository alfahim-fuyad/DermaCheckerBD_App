/// Riverpod providers: single Dio client → services → auth state.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../core/network/session_store.dart';
import '../models/user_models.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/content_services.dart';
import '../services/ext_service.dart';
import '../services/pdf_service.dart';
import '../services/prediction_service.dart';
import '../services/tracker_service.dart';

final apiClientProvider = ApiClient.provider;

final authServiceProvider =
    Provider<AuthService>((ref) => AuthService(ref.watch(apiClientProvider)));
final predictionServiceProvider = Provider<PredictionService>(
    (ref) => PredictionService(ref.watch(apiClientProvider)));
final trackerServiceProvider =
    Provider<TrackerService>((ref) => TrackerService(ref.watch(apiClientProvider)));
final chatServiceProvider =
    Provider<ChatService>((ref) => ChatService(ref.watch(apiClientProvider)));
final educationServiceProvider = Provider<EducationService>(
    (ref) => EducationService(ref.watch(apiClientProvider)));
final doctorsServiceProvider =
    Provider<DoctorsService>((ref) => DoctorsService(ref.watch(apiClientProvider)));
final dashboardServiceProvider = Provider<DashboardService>(
    (ref) => DashboardService(ref.watch(apiClientProvider)));
final questionnaireServiceProvider = Provider<QuestionnaireService>(
    (ref) => QuestionnaireService(ref.watch(apiClientProvider)));
final extServiceProvider =
    Provider<ExtService>((ref) => ExtService(ref.watch(apiClientProvider)));
final pdfServiceProvider =
    Provider<PdfService>((ref) => PdfService(ref.watch(apiClientProvider)));

// ---------------------------------------------------------------- auth state

class AuthState {
  const AuthState({
    this.token,
    this.user,
    this.bootstrapped = false,
  });

  final String? token;
  final DCUser? user;
  final bool bootstrapped;

  bool get isAuthed => token != null && token!.isNotEmpty;

  AuthState copyWith({
    String? token,
    DCUser? user,
    bool? bootstrapped,
    bool clearUser = false,
  }) {
    return AuthState(
      token: token ?? this.token,
      user: clearUser ? null : (user ?? this.user),
      bootstrapped: bootstrapped ?? this.bootstrapped,
    );
  }
}

/// Global auth controller: token persistence, session validation,
/// login / signup / logout / profile updates.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    _wireUnauthorized();
    return const AuthState();
  }

  void _wireUnauthorized() {
    ref.listen(apiClientProvider, (_, __) {});
    // The Dio client's onUnauthorized callback is set here once the
    // provider is alive; a mid-session 401 clears credentials.
    final client = ref.read(apiClientProvider);
    client.onUnauthorized = () async {
      await _clearCredentials();
      state = AuthState(bootstrapped: true);
    };
  }

  Future<void> _clearCredentials() async {
    final token = state.token;
    if (token != null && token.isNotEmpty) {
      try {
        await ref.read(authServiceProvider).logout(token: token);
      } catch (_) {
        // Best effort — server may be unreachable; clear locally regardless.
      }
    }
    state = AuthState(bootstrapped: true);
  }

  /// Splash bootstrap: restore the stored token and validate it with
  /// GET /api/auth/me/.
  Future<void> bootstrap() async {
    final token = await SessionStore.getToken();
    if (token == null || token.isEmpty) {
      state = AuthState(bootstrapped: true);
      return;
    }
    ref.read(apiClientProvider).setAuthHeader(token);
    try {
      final user = await ref.read(authServiceProvider).me(token: token);
      state = AuthState(token: token, user: user, bootstrapped: true);
    } catch (_) {
      // Invalid/expired token — fall back to guest mode.
      ref.read(apiClientProvider).setAuthHeader(null);
      state = AuthState(bootstrapped: true);
    }
  }

  Future<String?> login(String usernameOrEmail, String password) async {
    final token = await ref
        .read(authServiceProvider)
        .login(usernameOrEmail, password);
    final user = await ref.read(authServiceProvider).me(token: token);
    state = AuthState(token: token, user: user, bootstrapped: true);
    return token;
  }

  Future<void> signup({
    required String username,
    required String password,
    Map<String, dynamic>? profile,
  }) async {
    final user = await ref.read(authServiceProvider).signup(
          username: username,
          password: password,
          profile: profile,
        );
    final token = state.token;
    state = AuthState(token: token, user: user, bootstrapped: true);
  }

  Future<void> logout() => _clearCredentials();

  Future<void> refreshUser() async {
    final token = state.token;
    if (token == null) return;
    try {
      final user = await ref.read(authServiceProvider).me(token: token);
      state = state.copyWith(user: user);
    } catch (_) {
      // Keep the stale user; network errors shouldn't drop the session.
    }
  }

  Future<void> updateProfile(Map<String, dynamic> payload) async {
    final token = state.token;
    if (token == null) return;
    final user = await ref.read(authServiceProvider).updateProfile(
          token: token,
          email: payload['email'] as String?,
          name: payload['name'] as String?,
          profile: payload['profile'] as Map<String, dynamic>?,
        );
    state = state.copyWith(user: user);
  }

  /// Native Google sign-in via the backend token endpoint (extension).
  /// The UI layer calls google_sign_in first and passes the idToken here.
  Future<void> signInWithGoogleIdToken(String idToken) async {
    final user = await ref.read(authServiceProvider).googleNativeSignIn(idToken);
    if (user != null && state.token != null) {
      state = state.copyWith(user: user);
    }
  }
}

final authProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Riverpod providers: single Dio client → services → auth state
/// + the in-memory Guest Mode session (fully temporary).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../core/network/session_store.dart';
import '../models/prediction_models.dart';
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

// ---------------------------------------------------------------- guest mode

/// Guest Mode session state — the ONLY place a signed-out visitor's
/// prediction results live. Held purely in memory: no SessionStore, no
/// database, no server-side record. Restarting the app (or signing in /
/// out) drops everything, which is exactly the "completely temporary"
/// behaviour Guest Mode requires.
///
/// Feature matrix (Guest vs Logged-in):
/// - Skin Prediction ....... allowed (guest pipeline via /api/ext/guest/predict/)
/// - Prediction Result ..... temporary (this store, never saved)
/// - Prediction History .... not saved (History stays a signed-in feature)
/// - Prediction Tracker .... unavailable (signed-in only)
/// - PDF Report ............ temporary download (generated on-device)
/// - Medical Records ....... unavailable (signed-in only)
/// - Doctors / Warning Signs / Photo Guide / Library ... allowed (public)
class GuestSession {
  const GuestSession({
    this.results = const {},
    this.lastReferenceId = '',
  });

  /// Temporary results of this app session, keyed by reference id
  /// (`GUEST-XXXXXXXX` ids issued by the backend extension).
  final Map<String, PredictionRecord> results;

  /// Most recent temporary result (drives "Your last guest analysis" UI).
  final String lastReferenceId;

  bool get isEmpty => results.isEmpty;
  int get count => results.length;

  PredictionRecord? getById(String referenceId) => results[referenceId];

  PredictionRecord? get last =>
      lastReferenceId.isEmpty ? null : results[lastReferenceId];

  GuestSession withResult(PredictionRecord record) {
    // Keep only the most recent temporary results of this session —
    // guests never build a persistent history.
    final next = Map<String, PredictionRecord>.from(results)
      ..[record.referenceId] = record;
    const int maxGuestResults = 5;
    final overflow = next.length - maxGuestResults;
    if (overflow > 0) {
      final oldest = next.keys.take(overflow).toList();
      for (final key in oldest) {
        next.remove(key);
      }
    }
    return GuestSession(
      results: next,
      lastReferenceId: record.referenceId,
    );
  }
}

/// Controller for the temporary guest session. Deliberately does NOT touch
/// shared_preferences / secure storage — in-memory state dies with the app.
class GuestSessionController extends Notifier<GuestSession> {
  @override
  GuestSession build() => const GuestSession();

  void add(PredictionRecord record) {
    state = state.withResult(record);
  }

  void clear() => state = const GuestSession();
}

final guestSessionProvider =
    NotifierProvider<GuestSessionController, GuestSession>(
        GuestSessionController.new);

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

  /// Guest Mode = app bootstrapped but signed out. Every temporary feature
  /// checks this flag (scan, result, PDF); every saved feature simply
  /// requires [isAuthed].
  bool get isGuest => bootstrapped && !isAuthed;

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

  // -------------------------------------------------------------------
  // Profile merge: PUT /api/auth/me/ PERSISTS phone/sex/age/location
  // (verified against the live backend — the website's own profile page
  // shows the saved values), but GET /api/auth/me/ does NOT return them.
  // Without a merge the profile UI showed "—" right after every save and
  // on every app start ("profile update not working"). The app therefore
  // keeps the last saved profile per user in the secure store and merges
  // it into every user state produced from those endpoints.
  // -------------------------------------------------------------------

  DCUser _userWithProfile(DCUser user, Map<String, dynamic> profile) =>
      DCUser(
        id: user.id,
        username: user.username,
        email: user.email,
        firstName: user.firstName,
        lastName: user.lastName,
        profile: PatientProfile.fromJson(profile),
        isStaff: user.isStaff,
      );

  /// Merges the cached profile into [user] when the server response carried
  /// no profile data (the common case for /api/auth/me/). Best-effort: any
  /// storage failure returns [user] unchanged.
  Future<DCUser> _withCachedProfile(DCUser user) async {
    try {
      final p = user.profile;
      final serverHasProfile = p.phone.isNotEmpty ||
          p.sex.isNotEmpty ||
          p.age != null ||
          p.location.isNotEmpty;
      if (serverHasProfile) return user; // server returned real data
      final username = user.username.isNotEmpty
          ? user.username
          : ((await SessionStore.getUsername()) ?? '');
      if (username.isEmpty) return user;
      final cached = await SessionStore.getProfile(username);
      if (cached == null || cached.isEmpty) return user;
      return _userWithProfile(user, cached);
    } catch (_) {
      return user;
    }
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
      state = AuthState(
        token: token,
        user: await _withCachedProfile(user),
        bootstrapped: true,
      );
    } catch (_) {
      // Invalid/expired token — fall back to guest mode.
      ref.read(apiClientProvider).setAuthHeader(null);
      state = AuthState(bootstrapped: true);
    }
  }

  Future<String?> login(String usernameOrEmail, String password) async {
    // Guest Mode is completely temporary: signing in discards every
    // unsaved (in-memory) guest result. Guests are told this in the UI.
    ref.read(guestSessionProvider.notifier).clear();
    final token = await ref
        .read(authServiceProvider)
        .login(usernameOrEmail, password);
    final user = await ref.read(authServiceProvider).me(token: token);
    state = AuthState(
      token: token,
      user: await _withCachedProfile(user),
      bootstrapped: true,
    );
    return token;
  }

  Future<void> signup({
    required String username,
    required String password,
    Map<String, dynamic>? profile,
  }) async {
    // A new account never inherits temporary guest results.
    ref.read(guestSessionProvider.notifier).clear();
    final user = await ref.read(authServiceProvider).signup(
          username: username,
          password: password,
          profile: profile,
        );
    // AuthService.signup saved the DRF token to SessionStore and set the
    // client auth header — read it back so the app is genuinely signed in
    // right after signup. (Reading `state.token` here kept the state token
    // null: history, tracker, reliability, multi-image and uploads then all
    // behaved as signed out — login redirect / guest path — until the user
    // manually logged in again.)
    final stored = await SessionStore.getToken();
    final token = (stored != null && stored.isNotEmpty) ? stored : state.token;
    state = AuthState(token: token, user: user, bootstrapped: true);
  }

  Future<void> logout() async {
    // Signing out also drops any in-memory guest results from before/after
    // the session — the temporary store never bridges accounts.
    ref.read(guestSessionProvider.notifier).clear();
    await _clearCredentials();
  }

  Future<void> refreshUser() async {
    final token = state.token;
    if (token == null) return;
    try {
      final user = await ref.read(authServiceProvider).me(token: token);
      state =
          state.copyWith(user: await _withCachedProfile(user));
    } catch (_) {
      // Keep the stale user; network errors shouldn't drop the session.
    }
  }

  Future<void> updateProfile(Map<String, dynamic> payload) async {
    final token = state.token;
    if (token == null) return;
    final profile = payload['profile'] as Map<String, dynamic>?;
    final user = await ref.read(authServiceProvider).updateProfile(
          token: token,
          email: payload['email'] as String?,
          name: payload['name'] as String?,
          profile: profile,
        );
    // The PUT saved the profile fields server-side but its response (and
    // every later /api/auth/me/) carries no `profile` — merge the values
    // that were just saved into the state and cache them per user.
    var merged = user;
    if (profile != null) {
      merged = _userWithProfile(user, profile);
      final username = state.user?.username.isNotEmpty == true
          ? state.user!.username
          : user.username;
      if (username.isNotEmpty) {
        try {
          await SessionStore.saveProfile(username, profile);
        } catch (_) {
          // Cache write is best-effort — the server already saved.
        }
      }
    }
    state = state.copyWith(user: merged);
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

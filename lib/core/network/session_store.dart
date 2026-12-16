/// Secure token + lightweight session persistence.
/// Auth tokens live in flutter_secure_storage (Keystore-backed on Android).
library;

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionStore {
  SessionStore._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _tokenKey = 'dc_auth_token';
  static const _usernameKey = 'dc_username';

  /// Per-user profile cache (`dc_profile_<username>`), see AuthController —
  /// PUT /api/auth/me/ persists phone/sex/age/location but GET
  /// /api/auth/me/ does not return them, so the app keeps the last saved
  /// values here and merges them into the user state.
  static const _profilePrefix = 'dc_profile_';

  static Future<String?> getToken() => _storage.read(key: _tokenKey);

  static Future<void> saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  static Future<void> saveUsername(String username) =>
      _storage.write(key: _usernameKey, value: username);

  static Future<String?> getUsername() => _storage.read(key: _usernameKey);

  /// Caches the profile map the user just saved (per username).
  static Future<void> saveProfile(
      String username, Map<String, dynamic> profile) async {
    if (username.isEmpty) return;
    await _storage.write(
      key: '$_profilePrefix$username',
      value: jsonEncode(profile),
    );
  }

  /// Returns the cached profile for [username] (null when none saved).
  static Future<Map<String, dynamic>?> getProfile(String username) async {
    if (username.isEmpty) return null;
    final raw = await _storage.read(key: '$_profilePrefix$username');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? decoded.cast<String, dynamic>() : null;
    } catch (_) {
      return null;
    }
  }

  /// Deletes the session credentials (logout / expired session). The
  /// per-user profile caches are KEPT: they hold the user's own saved
  /// profile (encrypted, keyed per username) which /api/auth/me/ cannot
  /// return, so a re-login still shows it.
  static Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _usernameKey);
  }
}

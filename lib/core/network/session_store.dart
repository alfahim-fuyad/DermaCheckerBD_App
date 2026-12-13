/// Secure token + lightweight session persistence.
/// Auth tokens live in flutter_secure_storage (Keystore-backed on Android).
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionStore {
  SessionStore._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _tokenKey = 'dc_auth_token';
  static const _usernameKey = 'dc_username';

  static Future<String?> getToken() => _storage.read(key: _tokenKey);

  static Future<void> saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  static Future<void> saveUsername(String username) =>
      _storage.write(key: _usernameKey, value: username);

  static Future<String?> getUsername() => _storage.read(key: _usernameKey);

  /// Deletes every credential (logout / expired session).
  static Future<void> clear() => _storage.deleteAll();
}

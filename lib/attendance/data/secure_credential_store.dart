import 'package:auto_attendance/attendance/data/credential_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final class SecureCredentialStore implements CredentialStore {
  const new({this._storage = const FlutterSecureStorage()});

  static const usernameKey = 'siap_username';
  static const passwordKey = 'siap_password';
  static const tokenKey = 'siap_access_token';
  static const reLoginKey = 'siap_auth_requires_re_login';

  final FlutterSecureStorage _storage;

  @override
  Future<SiapCredentials?> readCredentials() async {
    final username = await _storage.read(key: usernameKey);
    final password = await _storage.read(key: passwordKey);
    if (username == null || password == null) return null;
    return SiapCredentials(username: username, password: password);
  }

  @override
  Future<void> saveCredentials(SiapCredentials credentials) async {
    await _storage.write(key: usernameKey, value: credentials.username);
    await _storage.write(key: passwordKey, value: credentials.password);
    await writeAuthRequiresReLogin(value: false);
  }

  @override
  Future<String?> readAccessToken() => _storage.read(key: tokenKey);

  @override
  Future<void> writeAccessToken(String? token) => token == null
      ? _storage.delete(key: tokenKey)
      : _storage.write(key: tokenKey, value: token);

  @override
  Future<bool> readAuthRequiresReLogin() async =>
      await _storage.read(key: reLoginKey) == 'true';

  @override
  Future<void> writeAuthRequiresReLogin({required bool value}) =>
      _storage.write(key: reLoginKey, value: value.toString());

  @override
  Future<void> clear() async {
    await _storage.delete(key: usernameKey);
    await _storage.delete(key: passwordKey);
    await _storage.delete(key: tokenKey);
    await _storage.delete(key: reLoginKey);
  }
}

import 'package:flutter/foundation.dart';

@immutable
final class SiapCredentials {
  const new({required this.username, required this.password});

  final String username;
  final String password;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SiapCredentials &&
          other.username == username &&
          other.password == password;

  @override
  int get hashCode => Object.hash(username, password);

  @override
  String toString() => 'SiapCredentials(username: $username, password: ***)';
}

abstract interface class CredentialStore {
  Future<SiapCredentials?> readCredentials();

  /// Saving new credentials clears the re-login flag.
  Future<void> saveCredentials(SiapCredentials credentials);

  Future<String?> readAccessToken();

  Future<void> writeAccessToken(String? token);

  Future<bool> readAuthRequiresReLogin();

  Future<void> writeAuthRequiresReLogin({required bool value});

  Future<void> clear();
}

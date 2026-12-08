import 'package:auto_attendance/attendance/data/credential_store.dart';

final class FakeCredentialStore implements CredentialStore {
  new({this.credentials, this.accessToken});

  SiapCredentials? credentials;
  String? accessToken;
  bool authRequiresReLogin = false;

  @override
  Future<SiapCredentials?> readCredentials() async => credentials;

  @override
  Future<void> saveCredentials(SiapCredentials credentials) async {
    this.credentials = credentials;
    authRequiresReLogin = false;
  }

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<void> writeAccessToken(String? token) async => accessToken = token;

  @override
  Future<bool> readAuthRequiresReLogin() async => authRequiresReLogin;

  @override
  Future<void> writeAuthRequiresReLogin({required bool value}) async =>
      authRequiresReLogin = value;

  @override
  Future<void> clear() async {
    credentials = null;
    accessToken = null;
    authRequiresReLogin = false;
  }
}

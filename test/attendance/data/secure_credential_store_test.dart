import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockStorage extends Mock implements FlutterSecureStorage;

void main() {
  late _MockStorage storage;
  late Map<String, String> data;

  setUp(() {
    storage = _MockStorage();
    data = {};
    when(() => storage.read(key: any(named: 'key')))
        .thenAnswer((i) async => data[i.namedArguments[#key] as String]);
    when(
      () => storage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((i) async {
      data[i.namedArguments[#key] as String] =
          i.namedArguments[#value] as String;
    });
    when(() => storage.delete(key: any(named: 'key'))).thenAnswer((i) async {
      data.remove(i.namedArguments[#key]);
    });
  });

  test(
    'round-trips credentials and clears the re-login flag on save',
    () async {
      final store = SecureCredentialStore(storage: storage);
      await store.writeAuthRequiresReLogin(value: true);
      expect(await store.readCredentials(), isNull);

      await store.saveCredentials(
        const SiapCredentials(username: 'u', password: 'p'),
      );

      expect(
        await store.readCredentials(),
        const SiapCredentials(username: 'u', password: 'p'),
      );
      expect(await store.readAuthRequiresReLogin(), isFalse);
    },
  );

  test('writes and deletes the access token', () async {
    final store = SecureCredentialStore(storage: storage);

    await store.writeAccessToken('tok');
    expect(await store.readAccessToken(), 'tok');

    await store.writeAccessToken(null);
    expect(await store.readAccessToken(), isNull);
  });

  test('SiapCredentials toString hides the password', () {
    expect(
      const SiapCredentials(username: 'u', password: 'secret').toString(),
      isNot(contains('secret')),
    );
  });

  test('clear removes credentials, access token, and re-login flag', () async {
    final store = SecureCredentialStore(storage: storage);
    await store.saveCredentials(
      const SiapCredentials(username: 'u', password: 'p'),
    );
    await store.writeAccessToken('tok');
    await store.writeAuthRequiresReLogin(value: true);

    await store.clear();

    expect(await store.readCredentials(), isNull);
    expect(await store.readAccessToken(), isNull);
    expect(await store.readAuthRequiresReLogin(), isFalse);
  });
}

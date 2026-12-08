import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:auto_attendance/background/attendance_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockSiapAuthenticator extends Mock implements SiapAuthenticator;

class _MockProfileApiClient extends Mock implements ProfileApiClient;

class _MockAttendanceScheduler extends Mock implements AttendanceScheduler;

void main() {
  setUpAll(() {
    registerFallbackValue(const SiapCredentials(username: 'u', password: 'p'));
  });

  group('SiapAuthRepository', () {
    late _MockSiapAuthenticator authenticator;
    late _MockProfileApiClient profileApiClient;
    late FakeCredentialStore credentialStore;
    late FakeDailyCheckStateStore dailyCheckStateStore;
    late FakeProfileSettingsStore profileSettingsStore;
    late _MockAttendanceScheduler scheduler;
    late Directory tempDir;
    late SavedLocationProvider savedLocationProvider;
    late SiapAuthRepository repository;

    const sampleProfile = ParticipantProfile(
      companyLatitude: -6.2345,
      companyLongitude: 106.8234,
      companyAddress: 'PT Magang Nusantara',
      offDays: ['Saturday', 'Sunday'],
    );

    setUp(() {
      authenticator = _MockSiapAuthenticator();
      profileApiClient = _MockProfileApiClient();
      credentialStore = FakeCredentialStore();
      dailyCheckStateStore = FakeDailyCheckStateStore();
      profileSettingsStore = FakeProfileSettingsStore();
      scheduler = _MockAttendanceScheduler();
      tempDir = Directory.systemTemp.createTempSync('auth_repo_test_');
      savedLocationProvider = SavedLocationProvider(
        storageFile: File('${tempDir.path}/saved_location.json'),
      );

      when(() => scheduler.syncSchedule(enabled: any(named: 'enabled')))
          .thenAnswer((_) async {});
      when(() => scheduler.cancelPeriodicCheck()).thenAnswer((_) async {});

      repository = SiapAuthRepository(
        authenticator: authenticator,
        profileApiClient: profileApiClient,
        credentialStore: credentialStore,
        dailyCheckStateStore: dailyCheckStateStore,
        profileSettingsStore: profileSettingsStore,
        attendanceScheduler: scheduler,
        savedLocationProvider: savedLocationProvider,
      );
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'checkSession returns unauthenticated when no credentials stored',
      () async {
        final status = await repository.checkSession();
        expect(status, const AuthSessionUnauthenticated());
      },
    );

    test(
      'checkSession returns reLoginRequired when background flag is set',
      () async {
        await credentialStore.saveCredentials(
          const SiapCredentials(username: 'intern@example.com', password: 'pw'),
        );
        await dailyCheckStateStore.setAuthReLoginRequired(true);

        final status = await repository.checkSession();
        expect(status, isA<AuthSessionReLoginRequired>());
      },
    );

    test(
      'checkSession returns authenticated and seeds profile when valid',
      () async {
        await credentialStore.saveCredentials(
          const SiapCredentials(username: 'intern@example.com', password: 'pw'),
        );
        when(() => profileApiClient.fetchProfile())
            .thenAnswer((_) async => sampleProfile);

        final status = await repository.checkSession();

        expect(status, const AuthSessionAuthenticated(sampleProfile));
        expect(
          status.hashCode,
          const AuthSessionAuthenticated(sampleProfile).hashCode,
        );
        final nonConstProfile = ParticipantProfile(
          companyLatitude: -6.2345,
          companyLongitude: 106.8234,
          companyAddress: 'PT Magang Nusantara',
          offDays: List<String>.unmodifiable(['Saturday', 'Sunday']),
        );
        expect(sampleProfile, nonConstProfile);
        expect(sampleProfile.hashCode, nonConstProfile.hashCode);
        expect(
          const AuthSessionUnauthenticated().hashCode,
          const AuthSessionUnauthenticated().hashCode,
        );
        expect(
          const AuthSessionReLoginRequired('r').hashCode,
          const AuthSessionReLoginRequired('r').hashCode,
        );
        final seeded = await profileSettingsStore.readSettings();
        expect(seeded?.companyLocation, 'PT Magang Nusantara');
        expect(seeded?.offDays, {DateTime.saturday, DateTime.sunday});
      },
    );

    test('checkSession returns reLoginRequired and sets flag on '
        'AuthCredentialsException', () async {
      await credentialStore.saveCredentials(
        const SiapCredentials(username: 'intern@example.com', password: 'pw'),
      );
      when(() => profileApiClient.fetchProfile())
          .thenThrow(const AuthCredentialsException('Token rejected.'));

      final status = await repository.checkSession();

      expect(status, const AuthSessionReLoginRequired('Token rejected.'));
      expect(await dailyCheckStateStore.isAuthReLoginRequired(), isTrue);
    });

    test('login saves credentials and token, clears re-login, seeds profile '
        'and location, and schedules periodic check', () async {
      await dailyCheckStateStore.setAuthReLoginRequired(true);
      await credentialStore.writeAuthRequiresReLogin(value: true);

      when(() => authenticator.login(any()))
          .thenAnswer((_) async => 'bearer-token-123');
      when(() => profileApiClient.fetchProfile())
          .thenAnswer((_) async => sampleProfile);

      final profile = await repository.login(
        username: '  intern@example.com ',
        password: 'secret',
      );

      expect(profile, sampleProfile);
      expect(
        await credentialStore.readCredentials(),
        const SiapCredentials(
          username: 'intern@example.com',
          password: 'secret',
        ),
      );
      expect(await credentialStore.readAccessToken(), 'bearer-token-123');
      expect(await credentialStore.readAuthRequiresReLogin(), isFalse);
      expect(await dailyCheckStateStore.isAuthReLoginRequired(), isFalse);

      final seeded = await profileSettingsStore.readSettings();
      expect(seeded?.companyLatitude, -6.2345);
      expect(seeded?.companyLongitude, 106.8234);
      expect(seeded?.companyLocation, 'PT Magang Nusantara');
      expect(seeded?.offDays, {DateTime.saturday, DateTime.sunday});

      final savedLoc = await savedLocationProvider.currentLocation();
      expect(savedLoc?.latitude, -6.2345);
      expect(savedLoc?.longitude, 106.8234);

      verify(() => scheduler.syncSchedule(enabled: true)).called(1);
    });

    test(
      'logout clears secure storage, re-login flag, and cancels task',
      () async {
        await credentialStore.saveCredentials(
          const SiapCredentials(username: 'intern@example.com', password: 'pw'),
        );
        await credentialStore.writeAccessToken('tok');
        await dailyCheckStateStore.setAuthReLoginRequired(true);

        await repository.logout();

        expect(await credentialStore.readCredentials(), isNull);
        expect(await credentialStore.readAccessToken(), isNull);
        expect(await credentialStore.readAuthRequiresReLogin(), isFalse);
        expect(await dailyCheckStateStore.isAuthReLoginRequired(), isFalse);
        verify(() => scheduler.cancelPeriodicCheck()).called(1);
      },
    );
  });

  group('FakeAuthRepository', () {
    test('supports deterministic login, re-login, and logout flows', () async {
      final fake = FakeAuthRepository();
      expect(await fake.checkSession(), const AuthSessionUnauthenticated());

      final profile = await fake.login(
        username: 'dev@example.com',
        password: 'dev-password',
      );
      expect(profile.companyAddress, isNotEmpty);
      expect(fake.lastUsername, 'dev@example.com');
      expect(await fake.checkSession(), AuthSessionAuthenticated(profile));

      await fake.logout();
      expect(await fake.checkSession(), const AuthSessionUnauthenticated());
    });
  });
}

import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockProfileApiClient extends Mock implements ProfileApiClient;

void main() {
  group('SavedLocationProvider', () {
    late Directory tempDir;
    late File storageFile;
    late _MockProfileApiClient profileApiClient;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('saved_location_test_');
      storageFile = File('${tempDir.path}/saved_location.json');
      profileApiClient = _MockProfileApiClient();
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'returns null when no coordinates are saved and no profile client',
      () async {
        final provider = SavedLocationProvider(storageFile: storageFile);
        expect(await provider.currentLocation(), isNull);
      },
    );

    test('persists and reloads saved coordinates across instances', () async {
      const snapshot = LocationSnapshot(
        latitude: -6.2088,
        longitude: 106.8456,
        accuracyMeters: 12.5,
      );

      final writer = SavedLocationProvider(storageFile: storageFile);
      await writer.save(snapshot);

      final reader = SavedLocationProvider(storageFile: storageFile);
      expect(await reader.currentLocation(), snapshot);
    });

    test('auto-seeds from /users/me once when storage is empty', () async {
      when(() => profileApiClient.fetchProfile()).thenAnswer(
        (_) async => const ParticipantProfile(
          offDays: ['Saturday', 'Sunday'],
          companyLatitude: -6.9175,
          companyLongitude: 107.6191,
        ),
      );

      final provider = SavedLocationProvider(
        storageFile: storageFile,
        profileApiClient: profileApiClient,
      );

      final first = await provider.currentLocation();
      final second = await provider.currentLocation();

      const expected = LocationSnapshot(
        latitude: -6.9175,
        longitude: 107.6191,
        accuracyMeters: 0,
      );
      expect(first, expected);
      expect(second, expected);
      verify(() => profileApiClient.fetchProfile()).called(1);
    });

    test('returns null if /users/me lacks coordinates or throws', () async {
      when(() => profileApiClient.fetchProfile())
          .thenAnswer((_) async => const ParticipantProfile(offDays: []));

      final provider = SavedLocationProvider(
        storageFile: storageFile,
        profileApiClient: profileApiClient,
      );
      expect(await provider.currentLocation(), isNull);

      when(() => profileApiClient.fetchProfile())
          .thenThrow(Exception('network down'));
      expect(await provider.currentLocation(), isNull);
    });
  });
}

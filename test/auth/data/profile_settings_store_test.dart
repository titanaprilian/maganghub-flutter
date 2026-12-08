import 'dart:io';

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FileProfileSettingsStore', () {
    late Directory tempDir;
    late File storageFile;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('profile_settings_test_');
      storageFile = File('${tempDir.path}/profile_settings.json');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('seeds coordinates and off-days when not yet customized', () async {
      final store = FileProfileSettingsStore(storageFile: storageFile);
      const profile = ParticipantProfile(
        companyLatitude: -6.2,
        companyLongitude: 106.8,
        companyAddress: 'Jl. Gatot Subroto No. 51',
        offDays: ['Saturday', 'Sunday'],
      );

      final seeded = await store.seedFromProfile(profile);

      expect(seeded.companyLatitude, -6.2);
      expect(seeded.companyLongitude, 106.8);
      expect(seeded.companyLocation, 'Jl. Gatot Subroto No. 51');
      expect(seeded.offDays, {DateTime.saturday, DateTime.sunday});
      expect(seeded.locationCustomized, isFalse);
      expect(seeded.offDaysCustomized, isFalse);

      final persisted = await FileProfileSettingsStore(storageFile: storageFile)
          .readSettings();
      expect(persisted, seeded);
    });

    test(
      'preserves customized coordinates and off-days when seeding',
      () async {
        final store = FileProfileSettingsStore(storageFile: storageFile);
        await store.saveSettings(
          const SeededProfileSettings(
            companyLatitude: -7,
            companyLongitude: 110.4,
            companyLocation: 'Custom Office',
            offDays: {DateTime.sunday},
            locationCustomized: true,
            offDaysCustomized: true,
          ),
        );

        const profile = ParticipantProfile(
          companyLatitude: -6.2,
          companyLongitude: 106.8,
          companyAddress: 'Server Office',
          offDays: ['Saturday', 'Sunday'],
        );

        final seeded = await store.seedFromProfile(profile);

        expect(seeded.companyLatitude, -7.0);
        expect(seeded.companyLongitude, 110.4);
        expect(seeded.companyLocation, 'Custom Office');
        expect(seeded.offDays, {DateTime.sunday});
        expect(seeded.locationCustomized, isTrue);
        expect(seeded.offDaysCustomized, isTrue);
      },
    );
  });

  group('FakeProfileSettingsStore', () {
    test('seeds uncustomized fields and respects customized flags', () async {
      final store = FakeProfileSettingsStore();
      const profile = ParticipantProfile(
        companyLatitude: -6.2,
        companyLongitude: 106.8,
        companyAddress: 'Kemnaker',
        offDays: ['Sabtu', 'Minggu'],
      );

      final first = await store.seedFromProfile(profile);
      expect(first.companyLocation, 'Kemnaker');
      expect(first.offDays, {DateTime.saturday, DateTime.sunday});

      await store.saveSettings(
        first.copyWith(
          companyLocation: 'My Custom Pin',
          locationCustomized: true,
        ),
      );

      final second = await store.seedFromProfile(
        const ParticipantProfile(
          companyLatitude: -1,
          companyLongitude: 100,
          companyAddress: 'New Address',
          offDays: ['Friday'],
        ),
      );

      expect(second.companyLocation, 'My Custom Pin');
      expect(second.offDays, {DateTime.friday});

      final cleared = await store.seedFromProfile(
        const ParticipantProfile(offDays: ['Monday']),
      );
      expect(cleared.companyLocation, 'My Custom Pin');
      expect(cleared.offDays, {DateTime.monday});
      expect(
        cleared.copyWith(companyLocation: 'Other').hashCode,
        isNot(equals(cleared.hashCode)),
      );

      final uncustomized = const SeededProfileSettings(
        companyLocation: 'Existing',
      ).copyWith(offDays: {DateTime.tuesday});
      expect(
        mergeProfileSeed(
          uncustomized,
          const ParticipantProfile(offDays: []),
        ).companyLocation,
        'Existing',
      );
    });
  });
}

import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAttendanceApiClient extends Mock implements AttendanceApiClient;

void main() {
  group('Attendance fakes and repository', () {
    test('FakeClock returns configured time', () {
      final initial = DateTime.utc(2026, 3, 15, 7, 30);
      final clock = FakeClock(initial);
      expect(clock.now(), equals(initial));

      final updated = DateTime.utc(2026, 3, 15, 8);
      clock.currentTime = updated;
      expect(clock.now(), equals(updated));
    });

    test('FakeLocationProvider returns configured snapshot', () async {
      const snapshot = LocationSnapshot(
        latitude: -6.2,
        longitude: 106.8,
        accuracyMeters: 12,
      );
      const duplicate = LocationSnapshot(
        latitude: -6.2,
        longitude: 106.8,
        accuracyMeters: 12,
      );
      final provider = FakeLocationProvider(location: snapshot);

      expect(await provider.currentLocation(), equals(duplicate));
      expect(snapshot.hashCode, equals(duplicate.hashCode));
    });

    test('FakeAttendanceApiClient tracks status and check-in calls', () async {
      final now = DateTime.utc(2026, 3, 15, 8, 5);
      final client = FakeAttendanceApiClient();

      final initial = await client.fetchTodayStatus(now: now);
      expect(
        initial,
        equals(const AttendanceRecord(status: AttendanceStatus.notCheckedIn)),
      );
      expect(client.fetchCount, equals(1));

      final updated = await client.submitCheckIn(now: now);
      expect(
        updated,
        equals(
          AttendanceRecord(
            status: AttendanceStatus.checkedIn,
            checkedInAt: now,
          ),
        ),
      );
      expect(
        updated.hashCode,
        equals(
          AttendanceRecord(
            status: AttendanceStatus.checkedIn,
            checkedInAt: now,
          ).hashCode,
        ),
      );
      expect(client.checkInCount, equals(1));
    });

    test('FakeAttendanceNotifier records sent notifications', () async {
      final notifier = FakeAttendanceNotifier();

      await notifier.notify(title: 'Attendance', body: 'Check-in recorded');

      expect(
        notifier.sentNotifications,
        equals([(title: 'Attendance', body: 'Check-in recorded')]),
      );
    });

    test(
      'AttendanceRepository delegates fetchTodayStatus with clock',
      () async {
        final apiClient = _MockAttendanceApiClient();
        final now = DateTime.utc(2026, 3, 15, 8);
        final record = AttendanceRecord(
          status: AttendanceStatus.checkedIn,
          checkedInAt: now,
        );
        when(() => apiClient.fetchTodayStatus(now: now))
            .thenAnswer((_) async => record);

        final repository = AttendanceRepository(
          apiClient: apiClient,
          clock: FakeClock(now),
        );

        expect(await repository.fetchTodayStatus(), equals(record));
        verify(() => apiClient.fetchTodayStatus(now: now)).called(1);
      },
    );
  });
}

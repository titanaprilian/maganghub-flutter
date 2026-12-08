import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AttendanceService', () {
    test('stores injected interfaces and runs scheduled check', () async {
      final clock = FakeClock(DateTime.utc(2026, 6, 1, 9));
      final apiClient = FakeAttendanceApiClient();
      final locationProvider = FakeLocationProvider();
      final notifier = FakeAttendanceNotifier();

      final service = AttendanceService(
        clock: clock,
        apiClient: apiClient,
        locationProvider: locationProvider,
        notifier: notifier,
      );

      expect(service.clock, same(clock));
      expect(service.apiClient, same(apiClient));
      expect(service.locationProvider, same(locationProvider));
      expect(service.notifier, same(notifier));
      expect(await service.runScheduledCheck(), isTrue);
    });
  });
}

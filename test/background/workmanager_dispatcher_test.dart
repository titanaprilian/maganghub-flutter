import 'package:auto_attendance/attendance/attendance.dart';
import 'package:auto_attendance/background/workmanager_dispatcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('workmanager_dispatcher', () {
    test(
      'buildBackgroundAttendanceService wires fake implementations',
      () async {
        final service = buildBackgroundAttendanceService();

        expect(service.clock, isA<FakeClock>());
        expect(service.apiClient, isA<FakeAttendanceApiClient>());
        expect(service.locationProvider, isA<FakeLocationProvider>());
        expect(service.notifier, isA<FakeAttendanceNotifier>());
        expect(await service.runScheduledCheck(), isTrue);
      },
    );
  });
}

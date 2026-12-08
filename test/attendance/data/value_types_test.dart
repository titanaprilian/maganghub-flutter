import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Holiday has value equality', () {
    Holiday make(String name) => Holiday(date: '2026-01-01', name: name);
    final a = make('NY');
    final b = make('NY');
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  test('SiapCredentials has value equality', () {
    SiapCredentials make(String user) =>
        SiapCredentials(username: user, password: 'p');
    final a = make('u');
    final b = make('u');
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  test('LocationSnapshot has value equality', () {
    LocationSnapshot make(double lat) =>
        LocationSnapshot(latitude: lat, longitude: 2, accuracyMeters: 3);
    final a = make(1);
    final b = make(1);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  test('AttendanceState.copyWith replaces only given fields', () {
    const state = AttendanceState(
      record: AttendanceRecord(status: AttendanceStatus.notCheckedIn),
    );
    final next = state.copyWith(viewStatus: AttendanceViewStatus.loaded);
    expect(next.viewStatus, AttendanceViewStatus.loaded);
    expect(next.record, state.record);

    final withRecord = state.copyWith(
      // Non-const so the runtime constructor path is covered.
      // ignore: prefer_const_constructors
      record: AttendanceRecord(status: AttendanceStatus.checkedIn),
    );
    expect(withRecord.viewStatus, state.viewStatus);
    expect(withRecord.record.status, AttendanceStatus.checkedIn);
  });

  test('exceptions describe themselves without secrets', () {
    expect(const AuthCredentialsException().toString(), contains('rejected'));
    expect(
      const SsoFlowException(step: 2, message: 'm').toString(),
      contains('step 2'),
    );
    expect(
      const MagangHubApiException(message: 'm', statusCode: 500).toString(),
      contains('500'),
    );
  });

  test(
    'FakeCredentialStore.saveCredentials clears the re-login flag',
    () async {
      final store = FakeCredentialStore()..authRequiresReLogin = true;
      const credentials = SiapCredentials(username: 'u', password: 'p');

      await store.saveCredentials(credentials);

      expect(await store.readCredentials(), credentials);
      expect(await store.readAuthRequiresReLogin(), isFalse);
    },
  );
}

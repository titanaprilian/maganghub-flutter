import 'package:auto_attendance/attendance/data/daily_check_state.dart';

final class FakeDailyCheckStateStore implements DailyCheckStateStore {
  new({this._authRequiresReLogin = false});

  bool _authRequiresReLogin;
  final Map<String, DailyCheckState> _days = <String, DailyCheckState>{};

  @override
  Future<bool> isAuthReLoginRequired() async => _authRequiresReLogin;

  @override
  Future<void> setAuthReLoginRequired(bool value) async {
    _authRequiresReLogin = value;
  }

  @override
  Future<DailyCheckState> loadDay(String wibDate) async =>
      _days[wibDate] ?? DailyCheckState(date: wibDate);

  @override
  Future<void> saveDay(DailyCheckState state) async {
    _days[state.date] = state;
  }
}

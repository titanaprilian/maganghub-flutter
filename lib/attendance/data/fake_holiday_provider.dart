import 'package:auto_attendance/attendance/data/holiday_provider.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';

final class FakeHolidayProvider implements HolidayProvider {
  new({this.holidays = const [], this.errorToThrow});

  List<Holiday> holidays;
  Exception? errorToThrow;
  int fetchCount = 0;

  @override
  Future<Holiday?> findNationalHoliday(String date) async {
    fetchCount += 1;
    final error = errorToThrow;
    if (error != null) throw error;
    for (final holiday in holidays) {
      if (holiday.date == date) return holiday;
    }
    return null;
  }
}

import 'package:auto_attendance/attendance/data/magang_hub_models.dart';

abstract interface class HolidayProvider {
  Future<Holiday?> findNationalHoliday(String date);
}

final class ApiHolidayProvider implements HolidayProvider {
  const new(this._apiClient);

  final HolidayApiClient _apiClient;

  @override
  Future<Holiday?> findNationalHoliday(String date) async {
    final holidays = await _apiClient.fetchNationalHolidays();
    for (final holiday in holidays) {
      if (holiday.date == date) return holiday;
    }
    return null;
  }
}

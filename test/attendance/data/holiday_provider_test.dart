import 'package:auto_attendance/attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockHolidayApiClient extends Mock implements HolidayApiClient;

void main() {
  group('ApiHolidayProvider', () {
    test('returns matching national holiday for date', () async {
      final apiClient = _MockHolidayApiClient();
      const expected = Holiday(
        date: '2026-06-01',
        name: 'Hari Lahir Pancasila',
      );
      when(apiClient.fetchNationalHolidays).thenAnswer(
        (_) async => const [
          expected,
          Holiday(date: '2026-08-17', name: 'Hari Kemerdekaan RI'),
        ],
      );

      final provider = ApiHolidayProvider(apiClient);
      final found = await provider.findNationalHoliday('2026-06-01');

      expect(found, equals(expected));
    });

    test('returns null when date is not a national holiday', () async {
      final apiClient = _MockHolidayApiClient();
      when(apiClient.fetchNationalHolidays).thenAnswer(
        (_) async => const [
          Holiday(date: '2026-08-17', name: 'Hari Kemerdekaan RI'),
        ],
      );

      final provider = ApiHolidayProvider(apiClient);
      final found = await provider.findNationalHoliday('2026-06-02');

      expect(found, isNull);
    });
  });

  group('FakeHolidayProvider', () {
    test('returns configured holiday or throws configured error', () async {
      const holiday = Holiday(date: '2026-06-01', name: 'Hari Lahir Pancasila');
      final provider = FakeHolidayProvider(holidays: const [holiday]);

      expect(await provider.findNationalHoliday('2026-06-01'), equals(holiday));
      expect(await provider.findNationalHoliday('2026-06-02'), isNull);

      provider.errorToThrow = const MagangHubApiException(
        message: 'network down',
      );
      await expectLater(
        () => provider.findNationalHoliday('2026-06-01'),
        throwsA(isA<MagangHubApiException>()),
      );
    });
  });
}

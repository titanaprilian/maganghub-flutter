import 'package:flutter/foundation.dart';

@immutable
final class ParticipantProfile {
  const new({
    required this.offDays,
    this.companyLatitude,
    this.companyLongitude,
    this.companyAddress = '',
  });

  factory fromJson(Map<String, dynamic> json) {
    final data = json['data'];
    final raw = data is Map<String, dynamic> ? data : json;
    final offDays = raw['off_days'];
    return ParticipantProfile(
      companyLatitude: _asDouble(raw['internship_location_latitude']),
      companyLongitude: _asDouble(raw['internship_location_longitude']),
      companyAddress: raw['internship_company_address'] as String? ?? '',
      offDays: offDays is List ? offDays.map((day) => '$day').toList() : [],
    );
  }

  final double? companyLatitude;
  final double? companyLongitude;
  final String companyAddress;
  final List<String> offDays;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ParticipantProfile &&
          other.companyLatitude == companyLatitude &&
          other.companyLongitude == companyLongitude &&
          other.companyAddress == companyAddress &&
          listEquals(other.offDays, offDays);

  @override
  int get hashCode => Object.hash(
    companyLatitude,
    companyLongitude,
    companyAddress,
    Object.hashAll(offDays),
  );
}

@immutable
final class Holiday {
  const new({required this.date, required this.name});

  final String date;
  final String name;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Holiday && other.date == date && other.name == name;

  @override
  int get hashCode => Object.hash(date, name);
}

@immutable
final class AttendanceLogContent {
  const new({
    required this.activityLog,
    required this.lessonLearned,
    required this.obstacles,
  });

  final String activityLog;
  final String lessonLearned;
  final String obstacles;
}

@immutable
final class CheckInPayload {
  const new({
    required this.date,
    required this.latitude,
    required this.longitude,
    required this.location,
    required this.content,
  });

  final String date;
  final double latitude;
  final double longitude;
  final String location;
  final AttendanceLogContent content;

  Map<String, Object> toJson() => {
    'date': date,
    'status': 'PRESENT',
    'latitude': latitude,
    'longitude': longitude,
    'location': location,
    'activity_log': content.activityLog,
    'lesson_learned': content.lessonLearned,
    'obstacles': content.obstacles,
  };
}

abstract interface class ProfileApiClient {
  Future<ParticipantProfile> fetchProfile();
}

abstract interface class HolidayApiClient {
  /// National holidays only, cached after the first successful fetch.
  Future<List<Holiday>> fetchNationalHolidays({bool refresh = false});
}

double? _asDouble(Object? value) => switch (value) {
  final num n => n.toDouble(),
  final String s => double.tryParse(s),
  _ => null,
};

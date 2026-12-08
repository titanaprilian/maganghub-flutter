import 'dart:convert';
import 'dart:io';

import 'package:auto_attendance/attendance/data/magang_hub_models.dart';
import 'package:auto_attendance/attendance/data/schedule_config.dart';
import 'package:flutter/foundation.dart';

@immutable
final class SeededProfileSettings {
  const new({
    this.companyLatitude,
    this.companyLongitude,
    this.companyLocation = '',
    this.offDays = const <int>{},
    this.locationCustomized = false,
    this.offDaysCustomized = false,
  });

  factory fromJson(Map<String, dynamic> json) {
    final rawOffDays = json['off_days'];
    final offDays = rawOffDays is List
        ? rawOffDays.whereType<num>().map((day) => day.toInt()).toSet()
        : const <int>{};
    return SeededProfileSettings(
      companyLatitude: (json['company_latitude'] as num?)?.toDouble(),
      companyLongitude: (json['company_longitude'] as num?)?.toDouble(),
      companyLocation: json['company_location'] as String? ?? '',
      offDays: Set<int>.unmodifiable(offDays),
      locationCustomized: json['location_customized'] as bool? ?? false,
      offDaysCustomized: json['off_days_customized'] as bool? ?? false,
    );
  }

  final double? companyLatitude;
  final double? companyLongitude;
  final String companyLocation;
  final Set<int> offDays;
  final bool locationCustomized;
  final bool offDaysCustomized;

  SeededProfileSettings copyWith({
    double? companyLatitude,
    double? companyLongitude,
    String? companyLocation,
    Set<int>? offDays,
    bool? locationCustomized,
    bool? offDaysCustomized,
  }) {
    return SeededProfileSettings(
      companyLatitude: companyLatitude ?? this.companyLatitude,
      companyLongitude: companyLongitude ?? this.companyLongitude,
      companyLocation: companyLocation ?? this.companyLocation,
      offDays: offDays ?? this.offDays,
      locationCustomized: locationCustomized ?? this.locationCustomized,
      offDaysCustomized: offDaysCustomized ?? this.offDaysCustomized,
    );
  }

  Map<String, Object?> toJson() => {
    'company_latitude': companyLatitude,
    'company_longitude': companyLongitude,
    'company_location': companyLocation,
    'off_days': offDays.toList()..sort(),
    'location_customized': locationCustomized,
    'off_days_customized': offDaysCustomized,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SeededProfileSettings &&
          other.companyLatitude == companyLatitude &&
          other.companyLongitude == companyLongitude &&
          other.companyLocation == companyLocation &&
          setEquals(other.offDays, offDays) &&
          other.locationCustomized == locationCustomized &&
          other.offDaysCustomized == offDaysCustomized;

  @override
  int get hashCode => Object.hash(
    companyLatitude,
    companyLongitude,
    companyLocation,
    Object.hashAll(offDays.toList()..sort()),
    locationCustomized,
    offDaysCustomized,
  );
}

abstract interface class ProfileSettingsStore {
  Future<SeededProfileSettings?> readSettings();

  Future<void> saveSettings(SeededProfileSettings settings);

  Future<SeededProfileSettings> seedFromProfile(ParticipantProfile profile);
}

SeededProfileSettings mergeProfileSeed(
  SeededProfileSettings? existing,
  ParticipantProfile profile,
) {
  final current = existing ?? const SeededProfileSettings();
  final parsedOffDays = ScheduleConfig.parseOffDays(profile.offDays);
  return SeededProfileSettings(
    companyLatitude: current.locationCustomized
        ? current.companyLatitude
        : (profile.companyLatitude ?? current.companyLatitude),
    companyLongitude: current.locationCustomized
        ? current.companyLongitude
        : (profile.companyLongitude ?? current.companyLongitude),
    companyLocation: current.locationCustomized
        ? current.companyLocation
        : (profile.companyAddress.isNotEmpty
              ? profile.companyAddress
              : current.companyLocation),
    offDays: current.offDaysCustomized ? current.offDays : parsedOffDays,
    locationCustomized: current.locationCustomized,
    offDaysCustomized: current.offDaysCustomized,
  );
}

final class FileProfileSettingsStore implements ProfileSettingsStore {
  const new({required this.storageFile});

  final File storageFile;

  @override
  Future<SeededProfileSettings?> readSettings() async {
    if (!storageFile.existsSync()) return null;
    final raw = await storageFile.readAsString();
    if (raw.trim().isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Profile settings must be a JSON object.');
    }
    return SeededProfileSettings.fromJson(decoded);
  }

  @override
  Future<void> saveSettings(SeededProfileSettings settings) async {
    await storageFile.parent.create(recursive: true);
    final temp = File('${storageFile.path}.tmp');
    await temp.writeAsString(jsonEncode(settings.toJson()), flush: true);
    await temp.rename(storageFile.path);
  }

  @override
  Future<SeededProfileSettings> seedFromProfile(
    ParticipantProfile profile,
  ) async {
    final merged = mergeProfileSeed(await readSettings(), profile);
    await saveSettings(merged);
    return merged;
  }
}

final class FakeProfileSettingsStore implements ProfileSettingsStore {
  new({SeededProfileSettings? initialSettings}) : _settings = initialSettings;

  SeededProfileSettings? _settings;

  @override
  Future<SeededProfileSettings?> readSettings() async => _settings;

  @override
  Future<void> saveSettings(SeededProfileSettings settings) async {
    _settings = settings;
  }

  @override
  Future<SeededProfileSettings> seedFromProfile(
    ParticipantProfile profile,
  ) async {
    final merged = mergeProfileSeed(_settings, profile);
    _settings = merged;
    return merged;
  }
}

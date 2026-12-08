import 'dart:convert';
import 'dart:io';

import 'package:auto_attendance/attendance/data/location_provider.dart';
import 'package:auto_attendance/attendance/data/magang_hub_models.dart';

final class SavedLocationProvider implements LocationProvider {
  const new({required this.storageFile, this._profileApiClient});

  final File storageFile;
  final ProfileApiClient? _profileApiClient;

  @override
  Future<LocationSnapshot?> currentLocation() async {
    final saved = await _readSaved();
    if (saved != null) return saved;
    return await seedFromProfile();
  }

  Future<LocationSnapshot?> seedFromProfile() async {
    final client = _profileApiClient;
    if (client == null) return null;
    try {
      final profile = await client.fetchProfile();
      final latitude = profile.companyLatitude;
      final longitude = profile.companyLongitude;
      if (latitude == null || longitude == null) return null;
      final snapshot = LocationSnapshot(
        latitude: latitude,
        longitude: longitude,
        accuracyMeters: 0,
      );
      await save(snapshot);
      return snapshot;
    } on Object {
      return null;
    }
  }

  Future<void> save(LocationSnapshot location) async {
    await storageFile.parent.create(recursive: true);
    final temp = File('${storageFile.path}.tmp');
    final encoded = jsonEncode(<String, Object>{
      'latitude': location.latitude,
      'longitude': location.longitude,
      'accuracy_meters': location.accuracyMeters,
    });
    await temp.writeAsString(encoded, flush: true);
    await temp.rename(storageFile.path);
  }

  Future<LocationSnapshot?> _readSaved() async {
    if (!storageFile.existsSync()) return null;
    final raw = await storageFile.readAsString();
    if (raw.trim().isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Saved location must be a JSON object.');
    }
    final latitude = (decoded['latitude'] as num?)?.toDouble();
    final longitude = (decoded['longitude'] as num?)?.toDouble();
    if (latitude == null || longitude == null) return null;
    final accuracy = (decoded['accuracy_meters'] as num?)?.toDouble() ?? 0;
    return LocationSnapshot(
      latitude: latitude,
      longitude: longitude,
      accuracyMeters: accuracy,
    );
  }
}

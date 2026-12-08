import 'package:flutter/foundation.dart';

@immutable
final class LocationSnapshot {
  const new({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocationSnapshot &&
          other.latitude == latitude &&
          other.longitude == longitude &&
          other.accuracyMeters == accuracyMeters;

  @override
  int get hashCode => Object.hash(latitude, longitude, accuracyMeters);
}

abstract interface class LocationProvider {
  Future<LocationSnapshot?> currentLocation();
}

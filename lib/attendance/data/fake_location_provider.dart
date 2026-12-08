import 'package:auto_attendance/attendance/data/location_provider.dart';

final class FakeLocationProvider implements LocationProvider {
  new({this.location});

  LocationSnapshot? location;

  @override
  Future<LocationSnapshot?> currentLocation() async => location;
}

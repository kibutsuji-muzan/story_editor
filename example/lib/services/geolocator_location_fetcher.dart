import 'package:geolocator/geolocator.dart';

/// Fetches device GPS coordinates using `geolocator` (permissions live in host app).
Future<({String label, double latitude, double longitude})?> fetchCurrentDeviceLocation() async {
  final enabled = await Geolocator.isLocationServiceEnabled();
  if (!enabled) return null;

  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied) {
    perm = await Geolocator.requestPermission();
  }
  if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
    return null;
  }

  final pos = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.medium,
      timeLimit: Duration(seconds: 8),
    ),
  );
  final latStr = pos.latitude.toStringAsFixed(3);
  final lonStr = pos.longitude.toStringAsFixed(3);
  return (
    label: '$latStr, $lonStr',
    latitude: pos.latitude,
    longitude: pos.longitude,
  );
}

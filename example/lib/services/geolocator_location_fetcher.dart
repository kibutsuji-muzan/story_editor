import 'package:geolocator/geolocator.dart';
import 'package:story_editor/story_editor.dart';

/// Fetches device GPS coordinates using `geolocator` after requesting location permission.
Future<({String label, double latitude, double longitude})?> fetchCurrentDeviceLocation() async {
  final enabled = await Geolocator.isLocationServiceEnabled();
  if (!enabled) return null;

  final perm = await PlatformPermissionService.instance.requestLocation();
  if (perm != StoryPermissionStatus.granted) return null;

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

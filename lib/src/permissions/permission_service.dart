import 'dart:async';
import 'package:permission_handler/permission_handler.dart' as ph;

/// Supported permission types for Story Editor & Camera.
enum StoryPermission {
  camera,
  microphone,
  photos,
  storage,
  location,
}

/// Status of a permission request.
enum StoryPermissionStatus {
  granted,
  denied,
  restricted,
  permanentlyDenied,
}

/// Abstract permission service interface.
abstract class PermissionService {
  Future<StoryPermissionStatus> checkPermission(StoryPermission permission);
  Future<StoryPermissionStatus> requestPermission(StoryPermission permission);
  Future<bool> hasPermission(StoryPermission permission);
  Future<Map<StoryPermission, StoryPermissionStatus>> requestCameraAndMic();
  Future<StoryPermissionStatus> requestMediaAccess();
  Future<StoryPermissionStatus> requestLocation();
}

/// Default permission service with sensible defaults and mock fallbacks for web/desktop/test.
class DefaultPermissionService implements PermissionService {
  static final DefaultPermissionService instance = DefaultPermissionService();

  final Map<StoryPermission, StoryPermissionStatus> _statusOverrides = {};

  void setMockStatus(StoryPermission permission, StoryPermissionStatus status) {
    _statusOverrides[permission] = status;
  }

  @override
  Future<StoryPermissionStatus> checkPermission(StoryPermission permission) async {
    return _statusOverrides[permission] ?? StoryPermissionStatus.granted;
  }

  @override
  Future<StoryPermissionStatus> requestPermission(StoryPermission permission) async {
    if (_statusOverrides.containsKey(permission)) {
      return _statusOverrides[permission]!;
    }
    // Default to granted for seamless development / simulator / web experience
    _statusOverrides[permission] = StoryPermissionStatus.granted;
    return StoryPermissionStatus.granted;
  }

  @override
  Future<bool> hasPermission(StoryPermission permission) async {
    final status = await checkPermission(permission);
    return status == StoryPermissionStatus.granted;
  }

  @override
  Future<Map<StoryPermission, StoryPermissionStatus>> requestCameraAndMic() async {
    final cam = await requestPermission(StoryPermission.camera);
    final mic = await requestPermission(StoryPermission.microphone);
    return {
      StoryPermission.camera: cam,
      StoryPermission.microphone: mic,
    };
  }

  @override
  Future<StoryPermissionStatus> requestMediaAccess() =>
      requestPermission(StoryPermission.photos);

  @override
  Future<StoryPermissionStatus> requestLocation() =>
      requestPermission(StoryPermission.location);
}

/// Real OS runtime permission service powered by `permission_handler`.
class PlatformPermissionService implements PermissionService {
  static final PlatformPermissionService instance = PlatformPermissionService();

  ph.Permission _mapPermission(StoryPermission permission) => switch (permission) {
        StoryPermission.camera => ph.Permission.camera,
        StoryPermission.microphone => ph.Permission.microphone,
        StoryPermission.photos => ph.Permission.photos,
        StoryPermission.storage => ph.Permission.storage,
        StoryPermission.location => ph.Permission.locationWhenInUse,
      };

  StoryPermissionStatus _mapStatus(ph.PermissionStatus status) {
    if (status.isGranted || status.isLimited || status.isProvisional) {
      return StoryPermissionStatus.granted;
    }
    if (status.isPermanentlyDenied) {
      return StoryPermissionStatus.permanentlyDenied;
    }
    if (status.isRestricted) {
      return StoryPermissionStatus.restricted;
    }
    return StoryPermissionStatus.denied;
  }

  @override
  Future<StoryPermissionStatus> checkPermission(StoryPermission permission) async {
    return _mapStatus(await _mapPermission(permission).status);
  }

  @override
  Future<StoryPermissionStatus> requestPermission(StoryPermission permission) async {
    return _mapStatus(await _mapPermission(permission).request());
  }

  @override
  Future<bool> hasPermission(StoryPermission permission) async {
    final status = await checkPermission(permission);
    return status == StoryPermissionStatus.granted;
  }

  @override
  Future<Map<StoryPermission, StoryPermissionStatus>> requestCameraAndMic() async {
    final results = await [
      ph.Permission.camera,
      ph.Permission.microphone,
    ].request();
    return {
      StoryPermission.camera:
          _mapStatus(results[ph.Permission.camera] ?? ph.PermissionStatus.denied),
      StoryPermission.microphone:
          _mapStatus(results[ph.Permission.microphone] ?? ph.PermissionStatus.denied),
    };
  }

  @override
  Future<StoryPermissionStatus> requestMediaAccess() =>
      requestPermission(StoryPermission.photos);

  @override
  Future<StoryPermissionStatus> requestLocation() =>
      requestPermission(StoryPermission.location);

  Future<bool> openSystemSettings() => ph.openAppSettings();
}

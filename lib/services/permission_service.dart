import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  static Future<bool> requestScanPermissions() async {
    // Desktop platforms don't need runtime permissions
    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return true;
    }

    try {
      final statuses = await [
        Permission.locationWhenInUse,
        Permission.activityRecognition,
        Permission.sensors,
      ].request();

      final locationGranted =
          statuses[Permission.locationWhenInUse]?.isGranted ?? false;
      return locationGranted;
    } catch (e) {
      debugPrint('Permission request error: $e');
      return true;
    }
  }

  static Future<bool> checkHasPermissions() async {
    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return true;
    }

    try {
      final status = await Permission.locationWhenInUse.status;
      return status.isGranted;
    } catch (_) {
      return true;
    }
  }
}

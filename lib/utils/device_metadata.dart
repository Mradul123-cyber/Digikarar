import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:android_id/android_id.dart';

class DeviceMetadata {
  final String deviceId;
  final String deviceModel;
  final String osVersion;
  final String appVersion;
  final double? latitude;
  final double? longitude;
  final DateTime timestamp;

  DeviceMetadata({
    required this.deviceId,
    required this.deviceModel,
    required this.osVersion,
    required this.appVersion,
    this.latitude,
    this.longitude,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'deviceId': deviceId,
      'deviceModel': deviceModel,
      'osVersion': osVersion,
      'appVersion': appVersion,
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  /// Create DeviceMetadata from Firestore map
  factory DeviceMetadata.fromMap(Map<String, dynamic> map) {
    return DeviceMetadata(
      deviceId: map['deviceId'] ?? 'Unknown',
      deviceModel: map['deviceModel'] ?? 'Unknown',
      osVersion: map['osVersion'] ?? 'Unknown',
      appVersion: map['appVersion'] ?? '1.0.0',
      latitude: map['latitude'] as double?,
      longitude: map['longitude'] as double?,
      timestamp: map['timestamp'] is String 
          ? DateTime.parse(map['timestamp'])
          : DateTime.now(),
    );
  }

  /// ========================================
  /// DEVICE ID CONFIGURATION
  /// ========================================
  /// For 4-PIN binding: Uses Android/iOS Device ID (persists across reinstalls)
  /// This allows users to keep their PIN even if they reinstall the app
  /// ========================================

  /// Gets persistent device identifier
  /// Android: Uses ANDROID_ID (unique per device/app combination)
  /// iOS: Uses identifierForVendor (unique per vendor/device)
  static Future<String> _getDeviceId() async {
    try {
      if (Platform.isAndroid) {
        // Use android_id package for proper ANDROID_ID
        // Returns 64-bit unique hex string like "9774d56d682e549c"
        const androidIdPlugin = AndroidId();
        final String? androidId = await androidIdPlugin.getId();
        
        if (androidId != null && androidId.isNotEmpty) {
          print('📱 Android ID: $androidId');
          return androidId;
        }
        
        // Fallback if permission issue
        return 'android_unknown';
      } else if (Platform.isIOS) {
        final deviceInfo = DeviceInfoPlugin();
        final iosInfo = await deviceInfo.iosInfo;
        // identifierForVendor persists across reinstalls ✅
        final iosId = iosInfo.identifierForVendor ?? 'ios_unknown';
        print('📱 iOS ID: $iosId');
        return iosId;
      }
      
      // Unsupported platform
      return 'unknown_platform';
      
    } catch (e) {
      print('Error getting device ID: $e');
      return 'error_$e';
    }
  }

  /// Captures device metadata including GPS location
  static Future<DeviceMetadata> capture() async {
    final deviceInfo = DeviceInfoPlugin();
    String deviceModel = 'Unknown';
    String osVersion = 'Unknown';

    // Get persistent device ID (Android/iOS ID for PIN binding)
    final deviceId = await _getDeviceId();

    try {
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        deviceModel = '${androidInfo.manufacturer} ${androidInfo.model}';
        osVersion = 'Android ${androidInfo.version.release} (SDK ${androidInfo.version.sdkInt})';
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        deviceModel = '${iosInfo.name} ${iosInfo.model}';
        osVersion = 'iOS ${iosInfo.systemVersion}';
      }
    } catch (e) {
      print('Error getting device info: $e');
    }

    // Get GPS location
    double? latitude;
    double? longitude;

    try {
      // Check location permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        // Get current position with timeout
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 10),
        );
        latitude = position.latitude;
        longitude = position.longitude;
      }
    } catch (e) {
      print('Error getting GPS location: $e');
      // Continue without GPS if unavailable
    }

    return DeviceMetadata(
      deviceId: deviceId,
      deviceModel: deviceModel,
      osVersion: osVersion,
      appVersion: '1.0.0', // TODO: Get from package_info_plus
      latitude: latitude,
      longitude: longitude,
      timestamp: DateTime.now(),
    );
  }

  /// Format GPS coordinates for display
  String getLocationString() {
    if (latitude == null || longitude == null) {
      return 'Location not captured';
    }
    return '${latitude!.toStringAsFixed(6)}, ${longitude!.toStringAsFixed(6)}';
  }

  /// Get formatted timestamp
  String getFormattedTimestamp() {
    return timestamp.toIso8601String();
  }
}

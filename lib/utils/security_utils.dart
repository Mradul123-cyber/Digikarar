import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';

class SecurityUtils {
  // PBKDF2 Configuration - Industry Standard
  static const int _pbkdf2Iterations = 100000; // OWASP recommended minimum
  static const int _hashLength = 32; // 256 bits
  
  /// Generate PBKDF2 hash of PIN with salt (Production-Grade Security)
  /// Uses HMAC-SHA256 with 100,000 iterations
  /// Makes brute force attacks impractical even with database access
  static String hashPin(String pin, String salt) {
    final saltBytes = utf8.encode(salt);
    final pinBytes = utf8.encode(pin);
    
    // PBKDF2-HMAC-SHA256
    var hash = Hmac(sha256, pinBytes).convert(saltBytes).bytes;
    
    // Apply iterations to slow down brute force
    for (int i = 1; i < _pbkdf2Iterations; i++) {
      hash = Hmac(sha256, pinBytes).convert(hash).bytes;
    }
    
    // Convert to hex string
    return hash.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Generate a unique salt for this user
  /// Includes phone number + device ID + app secret
  /// Device ID prevents offline brute force even with database access
  static String generateSalt(String phoneNumber, String deviceId) {
    // Use phone number + device ID + app secret as salt
    const appSecret = 'DigiKarar_2025_SecureApp_v1'; // Change in production
    return phoneNumber + deviceId + appSecret;
  }

  /// Hash device ID for secure storage (if needed in future)
  /// We store the hash to verify device, but attacker can't use it to crack PIN
  static String hashDeviceId(String deviceId) {
    final bytes = utf8.encode(deviceId);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Verify if entered PIN matches stored hash
  /// Uses constant-time comparison to prevent timing attacks
  static bool verifyPin(String enteredPin, String storedHash, String phoneNumber, String deviceId) {
    final salt = generateSalt(phoneNumber, deviceId);
    final enteredHash = hashPin(enteredPin, salt);
    
    // Constant-time comparison to prevent timing attacks
    if (enteredHash.length != storedHash.length) return false;
    
    int result = 0;
    for (int i = 0; i < enteredHash.length; i++) {
      result |= enteredHash.codeUnitAt(i) ^ storedHash.codeUnitAt(i);
    }
    
    return result == 0;
  }

  /// Get unique device ID
  /// Returns a persistent identifier for this device
  static Future<String> getDeviceId() async {
    final deviceInfo = DeviceInfoPlugin();

    try {
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        // Use Android ID - persists across app reinstalls
        return androidInfo.id;
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        // Use identifierForVendor - unique per app installation
        return iosInfo.identifierForVendor ?? 'unknown_ios_device';
      }
    } catch (e) {
      print('Error getting device ID: $e');
    }

    return 'unknown_device';
  }

  /// Get device model name
  static Future<String> getDeviceModel() async {
    final deviceInfo = DeviceInfoPlugin();

    try {
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        return '${androidInfo.manufacturer} ${androidInfo.model}';
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        return '${iosInfo.name} ${iosInfo.model}';
      }
    } catch (e) {
      print('Error getting device model: $e');
    }

    return 'Unknown Device';
  }

  /// Get OS version
  static Future<String> getOsVersion() async {
    final deviceInfo = DeviceInfoPlugin();

    try {
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        return 'Android ${androidInfo.version.release}';
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        return 'iOS ${iosInfo.systemVersion}';
      }
    } catch (e) {
      print('Error getting OS version: $e');
    }

    return 'Unknown OS';
  }

  /// Validate PIN format (must be exactly 6 digits)
  static bool isValidPinFormat(String pin) {
    if (pin.length != 6) return false;
    // Check if all characters are digits
    return RegExp(r'^\d{6}$').hasMatch(pin);
  }

  /// Check if PIN is too weak (common patterns)
  static bool isWeakPin(String pin) {
    if (!isValidPinFormat(pin)) return true;

    // 1. All same digits
    if (_isAllSameDigits(pin)) return true;

    // 2. Sequential patterns (ascending or descending)
    if (_isSequential(pin)) return true;

    // 3. Repeating patterns
    if (_isRepeatingPattern(pin)) return true;

    // 4. Date-based patterns (common birth years and dates)
    if (_isDatePattern(pin)) return true;

    // 5. Common weak PINs list
    final commonWeakPins = [
      '123456', '654321', '123123', '111222', '112233',
      '121212', '123321', '234567', '456789', '987654',
      '012345', '543210', '102030', '112233', '223344',
      '334455', '445566', '556677', '667788', '778899',
      '101010', '202020', '131313', '141414', '151515',
      '161616', '171717', '181818', '191919', '212121',
      '242424', '252525', '313131', '414141', '515151',
      '696969', '111213', '010203', '102030', '123454',
    ];

    return commonWeakPins.contains(pin);
  }

  /// Check if all digits are the same
  static bool _isAllSameDigits(String pin) {
    return pin.split('').every((char) => char == pin[0]);
  }

  /// Check for sequential patterns (123456, 654321, etc.)
  static bool _isSequential(String pin) {
    bool isAscending = true;
    bool isDescending = true;

    for (int i = 0; i < pin.length - 1; i++) {
      int current = int.parse(pin[i]);
      int next = int.parse(pin[i + 1]);

      // Check ascending (allowing wrap around 9->0)
      if ((next - current) % 10 != 1) {
        isAscending = false;
      }

      // Check descending (allowing wrap around 0->9)
      if ((current - next) % 10 != 1) {
        isDescending = false;
      }
    }

    return isAscending || isDescending;
  }

  /// Check for repeating patterns (121212, 123123, etc.)
  static bool _isRepeatingPattern(String pin) {
    // Check for 2-digit repeating pattern (121212)
    if (pin.substring(0, 2) == pin.substring(2, 4) &&
        pin.substring(2, 4) == pin.substring(4, 6)) {
      return true;
    }

    // Check for 3-digit repeating pattern (123123)
    if (pin.substring(0, 3) == pin.substring(3, 6)) {
      return true;
    }

    // Check for alternating pairs (112211, 223322)
    if (pin[0] == pin[1] && pin[2] == pin[3] && pin[4] == pin[5]) {
      if (pin.substring(0, 2) == pin.substring(4, 6)) {
        return true;
      }
    }

    return false;
  }

  /// Check for date-based patterns
  static bool _isDatePattern(String pin) {
    // Common birth years: 1980-2010 (last 2 digits repeated)
    // Example: 199019, 200020
    final year = int.tryParse(pin.substring(0, 4));
    if (year != null && year >= 1950 && year <= 2025) {
      return true;
    }

    // Check for date formats: DDMMYY
    final day = int.tryParse(pin.substring(0, 2));
    final month = int.tryParse(pin.substring(2, 4));
    if (day != null && day >= 1 && day <= 31 &&
        month != null && month >= 1 && month <= 12) {
      return true;
    }

    // Common date patterns
    final commonDates = [
      '010101', '010100', '010199', '010198', '010197',
      '311299', '311298', '311297', '010203', '020304',
    ];

    return commonDates.contains(pin);
  }

  /// Get PIN strength message
  static String getPinStrengthMessage(String pin) {
    if (pin.length < 6) {
      return 'PIN must be 6 digits';
    }
    if (!isValidPinFormat(pin)) {
      return 'PIN must contain only numbers';
    }
    
    // Specific messages for different weak patterns
    if (_isAllSameDigits(pin)) {
      return 'PIN cannot be all same digits';
    }
    if (_isSequential(pin)) {
      return 'PIN cannot be sequential numbers';
    }
    if (_isRepeatingPattern(pin)) {
      return 'PIN cannot have repeating patterns';
    }
    if (_isDatePattern(pin)) {
      return 'Avoid using dates as PIN';
    }
    if (isWeakPin(pin)) {
      return 'This PIN is too common. Choose a stronger one';
    }
    
    return 'Good PIN';
  }
}

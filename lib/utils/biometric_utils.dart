import 'package:local_auth/local_auth.dart';
import 'package:flutter/services.dart';

class BiometricUtils {
  static final LocalAuthentication _auth = LocalAuthentication();

  /// Authenticate the user using Device Credentials (PIN, Pattern, Fingerprint, Face).
  /// 
  /// Returns [true] if:
  /// - User successfully validates
  /// - OR Device has no security set -> Bypass as requested
  /// 
  /// Returns [false] if:
  /// - User cancels or fails authentication
  static Future<bool> authenticate({
    String reason = 'Please authenticate to continue',
  }) async {
    try {
      // Check if device has any security enabled
      final bool canCheckBiometrics = await _auth.canCheckBiometrics;
      
      // If no security is set, bypass authentication
      if (!canCheckBiometrics) {
        return true;
      }

      // Attempt authentication (fingerprint, face, or device credentials)
      final bool authenticated = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
        sensitiveTransaction: false,
      );
      
      return authenticated;
      
    } on PlatformException catch (e) {
      // Handle errors indicating no security is enrolled (bypass to avoid lockout)
      if (e.code == 'NotAvailable' || 
          e.code == 'NotEnrolled' || 
          e.code == 'PasscodeNotSet' ||
          e.message?.toLowerCase().contains('not enrolled') == true) {
        return true;
      }
      
      // User cancelled or authentication failed
      return false;
      
    } catch (e) {
      final errorString = e.toString().toLowerCase();
      
      // Check for "no credentials" errors (bypass)
      if (errorString.contains('nocredentialsset') ||
          errorString.contains('no credentials') ||
          errorString.contains('notenrolled') ||
          errorString.contains('not enrolled') ||
          errorString.contains('passcodnotset') ||
          errorString.contains('notavailable')) {
        return true;
      }
      
      // Check for user cancellation (deny)
      if (errorString.contains('cancel') || 
          errorString.contains('authenticationcanceled') ||
          errorString.contains('usercanceled')) {
        return false;
      }
      
      // For any other unexpected error, bypass to avoid locking user out
      return true;
    }
  }
}

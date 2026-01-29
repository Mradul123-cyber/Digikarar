import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

/// User Profile Caching Service
/// Provides fast, offline-capable access to user profile data
class UserCacheService {
  static const String _cacheKeyPrefix = 'user_cache_';
  static const String _cacheTimestampPrefix = 'user_cache_timestamp_';
  static const Duration _cacheExpiry = Duration(hours: 24);

  /// Get user from cache or Firestore
  /// Returns cached data if available and not expired, otherwise fetches from Firestore
  static Future<UserModel?> getUser(String phoneNumber) async {
    try {
      // Try to get from cache first
      final cachedUser = await _getCachedUser(phoneNumber);
      final isExpired = await _isCacheExpired(phoneNumber);
      
      if (cachedUser != null && !isExpired) {
        print('✅ User loaded from cache: $phoneNumber');
        
        // Background sync to keep cache fresh
        _syncUserInBackground(phoneNumber);
        
        return cachedUser;
      }

      // Cache miss or expired - fetch from Firestore
      print('🔄 Fetching user from Firestore: $phoneNumber');
      final user = await _fetchUserFromFirestore(phoneNumber);
      
      if (user != null) {
        await _cacheUser(phoneNumber, user);
      }
      
      return user;
    } catch (e) {
      print('❌ Error getting user: $e');
      // Try to return cached data even if expired, better than nothing
      return await _getCachedUser(phoneNumber);
    }
  }

  /// Force refresh user from Firestore and update cache
  static Future<UserModel?> refreshUser(String phoneNumber) async {
    try {
      print('🔄 Force refreshing user: $phoneNumber');
      final user = await _fetchUserFromFirestore(phoneNumber);
      
      if (user != null) {
        await _cacheUser(phoneNumber, user);
      }
      
      return user;
    } catch (e) {
      print('❌ Error refreshing user: $e');
      return null;
    }
  }

  /// Update cached user data
  static Future<void> updateCache(String phoneNumber, UserModel user) async {
    await _cacheUser(phoneNumber, user);
  }

  /// Clear cached user data
  static Future<void> clearCache(String phoneNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_cacheKeyPrefix$phoneNumber');
      await prefs.remove('$_cacheTimestampPrefix$phoneNumber');
      print('🗑️ Cache cleared for: $phoneNumber');
    } catch (e) {
      print('❌ Error clearing cache: $e');
    }
  }

  /// Clear all cached user data
  static Future<void> clearAllCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      
      for (final key in keys) {
        if (key.startsWith(_cacheKeyPrefix) || key.startsWith(_cacheTimestampPrefix)) {
          await prefs.remove(key);
        }
      }
      
      print('🗑️ All user cache cleared');
    } catch (e) {
      print('❌ Error clearing all cache: $e');
    }
  }

  // Private helper methods

  static Future<UserModel?> _getCachedUser(String phoneNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedJson = prefs.getString('$_cacheKeyPrefix$phoneNumber');
      
      if (cachedJson == null) return null;
      
      final Map<String, dynamic> data = json.decode(cachedJson);
      return UserModel.fromFirestore(phoneNumber, data);
    } catch (e) {
      print('⚠️ Error reading cache: $e');
      return null;
    }
  }

  static Future<bool> _isCacheExpired(String phoneNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final timestamp = prefs.getInt('$_cacheTimestampPrefix$phoneNumber');
      
      if (timestamp == null) return true;
      
      final cacheTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
      final now = DateTime.now();
      
      return now.difference(cacheTime) > _cacheExpiry;
    } catch (e) {
      return true; // Consider expired on error
    }
  }

  static Future<UserModel?> _fetchUserFromFirestore(String phoneNumber) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(phoneNumber)
          .get();
      
      if (!doc.exists) return null;
      
      return UserModel.fromFirestore(phoneNumber, doc.data()!);
    } catch (e) {
      print('❌ Error fetching from Firestore: $e');
      return null;
    }
  }

  static Future<void> _cacheUser(String phoneNumber, UserModel user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Convert UserModel to JSON (you'll need to add toJson method to UserModel)
      final Map<String, dynamic> data = _userModelToJson(user);
      final jsonString = json.encode(data);
      
      await prefs.setString('$_cacheKeyPrefix$phoneNumber', jsonString);
      await prefs.setInt('$_cacheTimestampPrefix$phoneNumber', DateTime.now().millisecondsSinceEpoch);
      
      print('💾 User cached: $phoneNumber');
    } catch (e) {
      print('❌ Error caching user: $e');
    }
  }

  static void _syncUserInBackground(String phoneNumber) {
    // Fire and forget - update cache in background
    Future.microtask(() async {
      try {
        final user = await _fetchUserFromFirestore(phoneNumber);
        if (user != null) {
          await _cacheUser(phoneNumber, user);
          print('🔄 Background sync completed for: $phoneNumber');
        }
      } catch (e) {
        // Silent fail - cache will be updated on next explicit refresh
        print('⚠️ Background sync failed: $e');
      }
    });
  }

  // Helper to convert UserModel to JSON
  // This is a temporary method - should be added to UserModel class
  static Map<String, dynamic> _userModelToJson(UserModel user) {
    return {
      'phoneNumber': user.phoneNumber,
      'legalName': user.legalName,
      'profession': user.profession,
      'pincode': user.pincode,
      'state': user.state,
      'city': user.city,
      'address': user.address,
      'deviceId': user.deviceId,
      'deviceModel': user.deviceModel,
      'osVersion': user.osVersion,
      // 'pinHash': user.pinHash,  // ❌ NOT cached for security
      'createdAt': user.createdAt.toIso8601String(),
      'lastLoginAt': user.lastLoginAt?.toIso8601String(),
      'failedAttempts': user.failedAttempts,
      'lockedUntil': user.lockedUntil?.toIso8601String(),
      'fcmToken': user.fcmToken,
      'profilePictureUrl': user.profilePictureUrl,
      'isNameLocked': user.isNameLocked,
      'profileCompleted': user.profileCompleted,
      'nameLockedAt': user.nameLockedAt?.toIso8601String(),
      'agreementCount': user.agreementCount,
      'isActive': user.isActive,
    };
  }
}

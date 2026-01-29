import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Agreement List Caching Service
/// Provides fast, offline-capable access to user's agreements
class AgreementCacheService {
  static const String _cacheKeyPrefix = 'agreements_cache_';
  static const String _cacheTimestampPrefix = 'agreements_timestamp_';
  static const String _lastRefreshPrefix = 'agreements_last_refresh_';
  static const Duration _cacheExpiry = Duration(hours: 1); // Shorter expiry for agreements
  static const Duration _refreshThrottle = Duration(seconds: 10); // Prevent duplicate refreshes

  /// Get all agreements for a user (cached)
  static Future<List<Map<String, dynamic>>> getAgreements(String phoneNumber) async {
    try {
      // Try cache first
      final cachedAgreements = await _getCachedAgreements(phoneNumber);
      final isExpired = await _isCacheExpired(phoneNumber);
      
      if (cachedAgreements != null && !isExpired) {
        print('✅ Agreements loaded from cache: ${cachedAgreements.length} agreements');
        
        // Background sync
        _syncAgreementsInBackground(phoneNumber);
        
        return cachedAgreements;
      }

      // Fetch from Firestore
      print('🔄 Fetching agreements from Firestore for: $phoneNumber');
      final agreements = await _fetchAgreementsFromFirestore(phoneNumber);
      
      if (agreements.isNotEmpty) {
        await _cacheAgreements(phoneNumber, agreements);
      }
      
      return agreements;
    } catch (e) {
      print('❌ Error getting agreements: $e');
      // Return cached data even if expired
      return await _getCachedAgreements(phoneNumber) ?? [];
    }
  }

  /// Get agreements filtered by status
  static Future<List<Map<String, dynamic>>> getAgreementsByStatus(
    String phoneNumber,
    String status,
  ) async {
    final allAgreements = await getAgreements(phoneNumber);
    return allAgreements.where((a) => a['status'] == status).toList();
  }

  /// Get agreement counts by status
  static Future<Map<String, int>> getAgreementCounts(String phoneNumber) async {
    final allAgreements = await getAgreements(phoneNumber);
    
    final counts = {
      'total': allAgreements.length,
      'pending': 0,
      'active': 0,
      'completed': 0,
      'rejected': 0,
    };

    for (final agreement in allAgreements) {
      final status = agreement['status'] ?? 'pending';
      if (counts.containsKey(status)) {
        counts[status] = (counts[status] ?? 0) + 1;
      }
    }

    return counts;
  }

  /// Force refresh agreements from Firestore
  static Future<List<Map<String, dynamic>>> refreshAgreements(String phoneNumber) async {
    try {
      print('🔄 Force refreshing agreements: $phoneNumber');
      final agreements = await _fetchAgreementsFromFirestore(phoneNumber);
      
      if (agreements.isNotEmpty || await _getCachedAgreements(phoneNumber) != null) {
        // Cache even if empty to avoid repeated fetches
        await _cacheAgreements(phoneNumber, agreements);
        await _markRefreshTime(phoneNumber); // Mark refresh time
      }
      
      return agreements;
    } catch (e) {
      print('❌ Error refreshing agreements: $e');
      return [];
    }
  }

  /// Clear agreement cache for user
  static Future<void> clearCache(String phoneNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_cacheKeyPrefix$phoneNumber');
      await prefs.remove('$_cacheTimestampPrefix$phoneNumber');
      print('🗑️ Agreement cache cleared for: $phoneNumber');
    } catch (e) {
      print('❌ Error clearing cache: $e');
    }
  }

  /// Clear all agreement caches
  static Future<void> clearAllCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      
      for (final key in keys) {
        if (key.startsWith(_cacheKeyPrefix) || key.startsWith(_cacheTimestampPrefix)) {
          await prefs.remove(key);
        }
      }
      
      print('🗑️ All agreement caches cleared');
    } catch (e) {
      print('❌ Error clearing all caches: $e');
    }
  }

  // Private helper methods

  static Future<List<Map<String, dynamic>>?> _getCachedAgreements(String phoneNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedJson = prefs.getString('$_cacheKeyPrefix$phoneNumber');
      
      if (cachedJson == null) return null;
      
      final List<dynamic> data = json.decode(cachedJson);
      return data.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('⚠️ Error reading cached agreements: $e');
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
      return true;
    }
  }

  static Future<List<Map<String, dynamic>>> _fetchAgreementsFromFirestore(String phoneNumber) async {
    try {
      // Normalize phone number
      String normalizePhone(String phone) {
        String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
        if (digits.startsWith('91') && digits.length > 10) {
          digits = digits.substring(2);
        }
        return digits;
      }

      final userPhone = normalizePhone(phoneNumber);
      
      // Get all agreements
      final snapshot = await FirebaseFirestore.instance
          .collection('agreements')
          .get();

      final List<Map<String, dynamic>> userAgreements = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final workerPhone = normalizePhone(data['worker']?['phone'] ?? '');
        final clientPhone = normalizePhone(data['client']?['phone'] ?? '');
        
        // Include if user is worker or client
        if (workerPhone == userPhone || clientPhone == userPhone) {
          final agreement = {
            ...data,
            'agreementId': doc.id,
          };
          userAgreements.add(agreement);
        }
      }

      print('📥 Fetched ${userAgreements.length} agreements from Firestore');
      return userAgreements;
    } catch (e) {
      print('❌ Error fetching agreements from Firestore: $e');
      return [];
    }
  }

  static Future<void> _cacheAgreements(
    String phoneNumber,
    List<Map<String, dynamic>> agreements,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Convert Timestamps to strings for JSON encoding
      final serializedAgreements = agreements.map((agreement) {
        return _serializeAgreement(agreement);
      }).toList();
      
      // Convert to JSON
      final jsonString = json.encode(serializedAgreements);
      
      await prefs.setString('$_cacheKeyPrefix$phoneNumber', jsonString);
      await prefs.setInt('$_cacheTimestampPrefix$phoneNumber', DateTime.now().millisecondsSinceEpoch);
      
      print('💾 Cached ${agreements.length} agreements for: $phoneNumber');
    } catch (e) {
      print('❌ Error caching agreements: $e');
    }
  }

  /// Recursively convert Timestamps to ISO8601 strings
  static Map<String, dynamic> _serializeAgreement(Map<String, dynamic> data) {
    final Map<String, dynamic> result = {};
    
    data.forEach((key, value) {
      if (value is Timestamp) {
        // Convert Timestamp to ISO8601 string
        result[key] = value.toDate().toIso8601String();
      } else if (value is Map) {
        // Recursively handle nested maps
        result[key] = _serializeAgreement(Map<String, dynamic>.from(value));
      } else if (value is List) {
        // Handle lists (like payment milestones)
        result[key] = value.map((item) {
          if (item is Map) {
            return _serializeAgreement(Map<String, dynamic>.from(item));
          } else if (item is Timestamp) {
            return item.toDate().toIso8601String();
          }
          return item;
        }).toList();
      } else {
        result[key] = value;
      }
    });
    
    return result;
  }

  static void _syncAgreementsInBackground(String phoneNumber) {
    // Fire and forget - update cache in background
    Future.microtask(() async {
      try {
        // Check if we recently refreshed (within last 10 seconds)
        final shouldSkip = await _wasRecentlyRefreshed(phoneNumber);
        if (shouldSkip) {
          print('⏭️ Skipping background sync - refreshed recently');
          return;
        }
        
        final agreements = await _fetchAgreementsFromFirestore(phoneNumber);
        await _cacheAgreements(phoneNumber, agreements);
        await _markRefreshTime(phoneNumber);
        print('🔄 Background sync completed: ${agreements.length} agreements');
      } catch (e) {
        print('⚠️ Background sync failed: $e');
      }
    });
  }
  
  /// Check if agreements were refreshed recently
  static Future<bool> _wasRecentlyRefreshed(String phoneNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastRefresh = prefs.getInt('$_lastRefreshPrefix$phoneNumber');
      
      if (lastRefresh == null) return false;
      
      final lastRefreshTime = DateTime.fromMillisecondsSinceEpoch(lastRefresh);
      final now = DateTime.now();
      
      return now.difference(lastRefreshTime) < _refreshThrottle;
    } catch (e) {
      return false;
    }
  }
  
  /// Mark the time of last refresh
  static Future<void> _markRefreshTime(String phoneNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('$_lastRefreshPrefix$phoneNumber', DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      print('⚠️ Error marking refresh time: $e');
    }
  }
}

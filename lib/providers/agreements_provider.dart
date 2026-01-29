import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

/// Centralized agreement state manager with cross-app-restart caching
/// 
/// CACHING BEHAVIOR:
/// 1. During app session: Data cached in RAM (instant access)
/// 2. App closes: RAM cleared, but Firestore's disk cache remains
/// 3. App reopens: 
///    - Loads FROM DISK CACHE instantly (no Firestore reads!)
///    - Syncs in background (only fetches changed documents)
/// 
/// FIRESTORE READS:
/// - First ever launch: Fetches all user's agreements from cloud
/// - Subsequent launches: Loads from disk cache, syncs changes only
/// - Real-time updates: Only changed documents trigger reads
/// 
/// SETUP REQUIRED:
/// In main.dart, enable offline persistence:
/// ```dart
/// FirebaseFirestore.instance.settings = Settings(
///   persistenceEnabled: true,
///   cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
/// );
/// ```
class AgreementsProvider extends ChangeNotifier {
  final String userPhone;
  
  // Cached agreements data
  List<Map<String, dynamic>> _allAgreements = [];
  bool _isLoading = true;
  String? _error;
  
  // Firestore listener
  StreamSubscription<QuerySnapshot>? _agreementsSubscription;
  
  AgreementsProvider({required this.userPhone}) {
    _initListener();
  }
  
  // Getters
  bool get isLoading => _isLoading;
  String? get error => _error;
  List<Map<String, dynamic>> get allAgreements => _allAgreements;
  
  /// Initialize SINGLE Firestore listener
  void _initListener() {
    _isLoading = true;
    notifyListeners();
    
    // SINGLE snapshot listener for ALL user's agreements
    _agreementsSubscription = FirebaseFirestore.instance
        .collection('agreements')
        .orderBy('createdAt', descending: true)
        .snapshots(includeMetadataChanges: false)
        .listen(
      (snapshot) {
        _processAgreements(snapshot);
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (error) {
        _error = error.toString();
        _isLoading = false;
        notifyListeners();
      },
    );
  }
  
  /// Process and filter agreements for this user
  void _processAgreements(QuerySnapshot snapshot) {
    _allAgreements = snapshot.docs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return _isUserInvolved(data);
    }).map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      data['id'] = doc.id;
      return data;
    }).toList();
  }
  
  /// Check if user is involved in agreement
  bool _isUserInvolved(Map<String, dynamic> data) {
    final userPhoneNormalized = _normalizePhone(userPhone);
    final workerPhone = data['worker']?['phone']?.toString() ?? '';
    final clientPhone = data['client']?['phone']?.toString() ?? '';
    
    return _normalizePhone(workerPhone) == userPhoneNormalized || 
           _normalizePhone(clientPhone) == userPhoneNormalized;
  }
  
  String _normalizePhone(String phone) {
    String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.startsWith('91') && digits.length > 10) {
      digits = digits.substring(2);
    }
    return digits;
  }
  
  // === FILTERED GETTERS (No additional Firestore reads!) ===
  
  /// Pending agreements (not archived by user)
  List<Map<String, dynamic>> getPendingAgreements({bool excludeArchived = true}) {
    return _allAgreements.where((agreement) {
      final status = agreement['status'];
      if (status != 'pending') return false;
      if (excludeArchived && _isArchivedByUser(agreement)) return false;
      return true;
    }).toList();
  }
  
  /// Pending agreements sent to user (need action)
  List<Map<String, dynamic>> getPendingReceived() {
    return getPendingAgreements().where((agreement) {
      final creatorPhone = agreement['creatorPhone'] ?? '';
      return _normalizePhone(creatorPhone) != _normalizePhone(userPhone);
    }).toList();
  }
  
  /// Pending agreements sent by user (waiting for others)
  List<Map<String, dynamic>> getPendingSent() {
    return getPendingAgreements().where((agreement) {
      final creatorPhone = agreement['creatorPhone'] ?? '';
      return _normalizePhone(creatorPhone) == _normalizePhone(userPhone);
    }).toList();
  }
  
  /// Active agreements
  List<Map<String, dynamic>> getActiveAgreements({bool excludeArchived = true}) {
    return _allAgreements.where((agreement) {
      final status = agreement['status'];
      if (status != 'active') return false;
      if (excludeArchived && _isArchivedByUser(agreement)) return false;
      return true;
    }).toList();
  }
  
  /// Completed agreements (completed + rejected)
  List<Map<String, dynamic>> getCompletedAgreements({bool excludeArchived = true}) {
    return _allAgreements.where((agreement) {
      final status = agreement['status'];
      if (status != 'completed' && status != 'rejected') return false;
      if (excludeArchived && _isArchivedByUser(agreement)) return false;
      return true;
    }).toList();
  }
  
  /// Archived agreements
  List<Map<String, dynamic>> getArchivedAgreements() {
    return _allAgreements.where(_isArchivedByUser).toList();
  }
  
  /// Check if archived by current user
  bool _isArchivedByUser(Map<String, dynamic> agreement) {
    final archivedBy = agreement['archivedBy'] as List<dynamic>?;
    if (archivedBy == null) return false;
    
    final userPhoneNormalized = _normalizePhone(userPhone);
    return archivedBy.any((phone) => 
        _normalizePhone(phone.toString()) == userPhoneNormalized
    );
  }
  
  /// Get count of pending agreements needing action
  int getPendingActionCount() {
    return getPendingReceived().length;
  }
  
  /// Get count of archived agreements
  int getArchivedCount() {
    return getArchivedAgreements().length;
  }
  
  /// Get single agreement by ID (from cache, no Firestore read!)
  Map<String, dynamic>? getAgreementById(String agreementId) {
    try {
      return _allAgreements.firstWhere(
        (a) => a['agreementId'] == agreementId || a['id'] == agreementId
      );
    } catch (e) {
      return null;
    }
  }
  
  /// Search agreements
  List<Map<String, dynamic>> searchAgreements(String query, {String? status}) {
    final normalizedQuery = query.toLowerCase();
    
    var results = _allAgreements;
    
    // Filter by status if specified
    if (status != null) {
      if (status == 'completed') {
        results = getCompletedAgreements(excludeArchived: true);
      } else if (status == 'archived') {
        results = getArchivedAgreements();
      } else {
        results = results.where((a) => a['status'] == status).toList();
      }
    }
    
    // Apply search filter
    return results.where((agreement) {
      final agreementId = (agreement['agreementId'] ?? '').toString().toLowerCase();
      final agreementTitle = (agreement['agreementTitle'] ?? '').toString().toLowerCase();
      final workerName = (agreement['worker']?['name'] ?? '').toString().toLowerCase();
      final clientName = (agreement['client']?['name'] ?? '').toString().toLowerCase();
      final amount = (agreement['amount'] ?? 0).toString();
      
      return agreementId.contains(normalizedQuery) ||
             agreementTitle.contains(normalizedQuery) ||
             workerName.contains(normalizedQuery) ||
             clientName.contains(normalizedQuery) ||
             amount.contains(normalizedQuery);
    }).toList();
  }
  
  /// Refresh data manually (if needed)
  Future<void> refresh() async {
    // The listener will automatically update
    // This is just for pull-to-refresh indication
    return Future.delayed(const Duration(milliseconds: 500));
  }
  
  @override
  void dispose() {
    _agreementsSubscription?.cancel();
    super.dispose();
  }
}

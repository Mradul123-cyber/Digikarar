import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String userId; // Firestore document ID
  final String phoneNumber; // User's phone number
  final String pinHash; // Hashed 6-digit PIN
  final String deviceId; // Unique device identifier
  final String deviceModel; // Device model for audit
  final String osVersion; // OS version for audit
  final DateTime createdAt; // Account creation timestamp
  final DateTime lastLoginAt; // Last successful login
  final int failedAttempts; // Failed PIN attempts counter
  final DateTime? lockedUntil; // Temporary lock timestamp (null = not locked)
  final bool isActive; // Account status
  
  // Profile fields (MVP)
  final String? legalName; // User's legal name (required before use)
  final String? profession; // User's profession (optional)
  final String? city; // User's city (optional, for legal jurisdiction)
  final String? state; // User's state (optional, for legal jurisdiction)
  final String? pincode; // User's PIN code (optional, for precise location)
  final String? address; // User's address (optional)
  final String? profilePictureUrl; // Profile picture URL (optional)
  final bool profileCompleted; // Has user completed profile setup?
  final DateTime? nameLockedAt; // When name was locked (after first agreement)
  final int agreementCount; // Number of agreements created
  final String? fcmToken; // Firebase Cloud Messaging token for notifications

  UserModel({
    required this.userId,
    required this.phoneNumber,
    required this.pinHash,
    required this.deviceId,
    required this.deviceModel,
    required this.osVersion,
    required this.createdAt,
    required this.lastLoginAt,
    this.failedAttempts = 0,
    this.lockedUntil,
    this.isActive = true,
    this.legalName,
    this.profession,
    this.city,
    this.state,
    this.pincode,
    this.address,
    this.profilePictureUrl,
    this.profileCompleted = false,
    this.nameLockedAt,
    this.agreementCount = 0,
    this.fcmToken,
  });

  /// Convert UserModel to Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'phoneNumber': phoneNumber,
      'pinHash': pinHash,
      'deviceId': deviceId,
      'deviceModel': deviceModel,
      'osVersion': osVersion,
      'createdAt': createdAt.toIso8601String(),
      'lastLoginAt': lastLoginAt.toIso8601String(),
      'failedAttempts': failedAttempts,
      'lockedUntil': lockedUntil?.toIso8601String(),
      'isActive': isActive,
      'legalName': legalName,
      'profession': profession,
      'city': city,
      'state': state,
      'pincode': pincode,
      'address': address,
      'profilePictureUrl': profilePictureUrl,
      'profileCompleted': profileCompleted,
      'nameLockedAt': nameLockedAt?.toIso8601String(),
      'agreementCount': agreementCount,
      'fcmToken': fcmToken,
    };
  }

  /// Helper to parse DateTime from Firestore (String or Timestamp)
  static DateTime _parseDateTime(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    } else if (value is String) {
      return DateTime.parse(value);
    }
    return DateTime.now(); // Fallback
  }

  /// Helper to parse nullable DateTime from Firestore
  static DateTime? _parseNullableDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) {
      return value.toDate();
    } else if (value is String) {
      return DateTime.parse(value);
    }
    return null;
  }

  /// Create UserModel from Firestore document
  factory UserModel.fromFirestore(String docId, Map<String, dynamic> data) {
    return UserModel(
      userId: docId,
      phoneNumber: data['phoneNumber'] ?? '',
      pinHash: data['pinHash'] ?? '',
      deviceId: data['deviceId'] ?? '',
      deviceModel: data['deviceModel'] ?? '',
      osVersion: data['osVersion'] ?? '',
      createdAt: _parseDateTime(data['createdAt']),
      lastLoginAt: _parseDateTime(data['lastLoginAt']),
      failedAttempts: data['failedAttempts'] ?? 0,
      lockedUntil: _parseNullableDateTime(data['lockedUntil']),
      isActive: data['isActive'] ?? true,
      legalName: data['legalName'],
      profession: data['profession'],
      city: data['city'],
      state: data['state'],
      pincode: data['pincode'],
      address: data['address'],
      profilePictureUrl: data['profilePictureUrl'],
      profileCompleted: data['profileCompleted'] ?? false,
      nameLockedAt: _parseNullableDateTime(data['nameLockedAt']),
      agreementCount: data['agreementCount'] ?? 0,
      fcmToken: data['fcmToken'],
    );
  }

  /// Create a copy with updated fields
  UserModel copyWith({
    String? phoneNumber,
    String? pinHash,
    String? deviceId,
    String? deviceModel,
    String? osVersion,
    DateTime? createdAt,
    DateTime? lastLoginAt,
    int? failedAttempts,
    DateTime? lockedUntil,
    bool? isActive,
    String? legalName,
    String? profession,
    String? city,
    String? state,
    String? pincode,
    String? address,
    String? profilePictureUrl,
    bool? profileCompleted,
    DateTime? nameLockedAt,
    int? agreementCount,
    String? fcmToken,
  }) {
    return UserModel(
      userId: userId,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      pinHash: pinHash ?? this.pinHash,
      deviceId: deviceId ?? this.deviceId,
      deviceModel: deviceModel ?? this.deviceModel,
      osVersion: osVersion ?? this.osVersion,
      createdAt: createdAt ?? this.createdAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockedUntil: lockedUntil,
      isActive: isActive ?? this.isActive,
      legalName: legalName ?? this.legalName,
      profession: profession ?? this.profession,
      city: city ?? this.city,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      address: address ?? this.address,
      profilePictureUrl: profilePictureUrl ?? this.profilePictureUrl,
      profileCompleted: profileCompleted ?? this.profileCompleted,
      nameLockedAt: nameLockedAt ?? this.nameLockedAt,
      agreementCount: agreementCount ?? this.agreementCount,
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }

  /// Check if account is currently locked
  bool get isLocked {
    if (lockedUntil == null) return false;
    return DateTime.now().isBefore(lockedUntil!);
  }

  /// Get remaining lock time in minutes
  int get remainingLockMinutes {
    if (!isLocked) return 0;
    return lockedUntil!.difference(DateTime.now()).inMinutes;
  }

  /// Check if name is locked (cannot be changed without verification)
  bool get isNameLocked {
    return nameLockedAt != null || agreementCount > 0;
  }
}

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// FCM Notification Service for DigiKarar
/// Handles push notifications for agreement updates, security alerts, etc.
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  String? _fcmToken;
  String? get fcmToken => _fcmToken;

  /// Initialize FCM and local notifications (WITHOUT requesting permission)
  /// Permission will be requested through the custom dialog flow
  Future<void> initialize() async {
    // Check current permission status (don't request)
    NotificationSettings settings = await _firebaseMessaging.getNotificationSettings();

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('✅ Notification permission already granted');
      // Get FCM token only if permission is granted
      _fcmToken = await _firebaseMessaging.getToken();
    } else {
      print('ℹ️ Notification permission not granted yet - will be requested later');
    }

    // Listen for token refresh
    _firebaseMessaging.onTokenRefresh.listen((newToken) {
      _fcmToken = newToken;
      // Update token in Firestore if user is logged in
      _updateTokenInFirestore(newToken);
    });

    // Initialize local notifications
    await _initializeLocalNotifications();

    // Configure foreground notification presentation
    await _firebaseMessaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // Handle messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessage);
  }

  /// Request notification permission (called from custom dialog)
  /// Returns true if permission granted
  Future<bool> requestPermission() async {
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('✅ User granted notification permission');
      // Get FCM token after permission granted
      _fcmToken = await _firebaseMessaging.getToken();
      return true;
    } else {
      print('❌ User declined notification permission');
      return false;
    }
  }

  /// Initialize local notifications for Android
  Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );
  }

  /// Handle foreground messages
  void _handleForegroundMessage(RemoteMessage message) {
    print('📨 Foreground message: ${message.notification?.title}');
    _showLocalNotification(message);
  }

  /// Handle background messages (when app is opened from notification)
  void _handleBackgroundMessage(RemoteMessage message) {
    print('🔔 Background message opened: ${message.notification?.title}');
    _navigateBasedOnNotification(message);
  }

  /// Show local notification
  Future<void> _showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    // Determine notification priority based on type
    final notificationType = message.data['type'] ?? '';
    final priority = _getNotificationPriority(notificationType);

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'digikarar_channel',
      'DigiKarar Notifications',
      channelDescription: 'Notifications for agreements and security alerts',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      platformDetails,
      payload: message.data.toString(),
    );
  }

  /// Determine notification priority based on type
  Priority _getNotificationPriority(String type) {
    switch (type) {
      case 'account_locked':
      case 'pin_changed':
      case 'sensitive_info':
        return Priority.max; // High priority for security alerts
      case 'agreement_received':
        return Priority.high;
      default:
        return Priority.defaultPriority;
    }
  }

  /// Handle notification tap
  void _onNotificationTapped(NotificationResponse response) {
    print('🔔 Notification tapped: ${response.payload}');
    // Navigate based on payload
  }

  /// Navigate based on notification data
  void _navigateBasedOnNotification(RemoteMessage message) {
    final type = message.data['type'] ?? '';
    final data = message.data;

    // TODO: Implement navigation logic based on notification type
    print('Navigate to: $type with data: $data');
  }

  /// Normalize phone number by removing +91 prefix if present
  /// User documents are stored with just the 10-digit number
  String _normalizePhoneNumber(String phoneNumber) {
    // Remove +91 prefix if present
    if (phoneNumber.startsWith('+91')) {
      return phoneNumber.substring(3);
    }
    return phoneNumber;
  }

  /// Update FCM token in Firestore for a user
  Future<void> updateUserToken(String phoneNumber, String token) async {
    try {
      // Normalize phone number before using as document ID
      final normalizedPhone = _normalizePhoneNumber(phoneNumber);
      
      await FirebaseFirestore.instance
          .collection('users')
          .doc(normalizedPhone)
          .set({
        'fcmToken': token,
        'lastTokenUpdate': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      print('✅ FCM token updated for user: $normalizedPhone');
    } catch (e) {
      print('❌ Error updating FCM token: $e');
    }
  }

  /// Internal method to update token
  void _updateTokenInFirestore(String token) async {
    // Get current user phone from local storage or auth
    // Update in Firestore
  }

  /// Send notification to a specific user
  Future<void> sendNotificationToUser({
    required String phoneNumber,
    required String title,
    required String body,
    required String type,
    Map<String, dynamic>? additionalData,
  }) async {
    try {
      // Normalize phone number to match Firestore document ID
      // User documents are stored without +91 prefix
      final normalizedPhone = _normalizePhoneNumber(phoneNumber);
      print('🔍 Looking for FCM token for normalized phone: $normalizedPhone (original: $phoneNumber)');
      
      // Get user's FCM token from Firestore
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(normalizedPhone)
          .get();

      final fcmToken = userDoc.data()?['fcmToken'] as String?;
      if (fcmToken == null) {
        print('❌ No FCM token found for user: $normalizedPhone');
        return;
      }
      
      print('✅ Found FCM token for user: $normalizedPhone');

      // Store notification in Firestore for Cloud Functions to send
      await FirebaseFirestore.instance.collection('notifications').add({
        'to': normalizedPhone,  // Use normalized phone number
        'fcmToken': fcmToken,
        'title': title,
        'body': body,
        'type': type,
        'data': additionalData ?? {},
        'createdAt': FieldValue.serverTimestamp(),
        'sent': false,
      });

      print('✅ Notification queued for: $normalizedPhone');
    } catch (e) {
      print('❌ Error sending notification: $e');
    }
  }

  // ============================================
  // SPECIFIC NOTIFICATION TRIGGERS
  // ============================================

  /// Notify user when they receive a new agreement
  Future<void> notifyAgreementReceived({
    required String recipientPhone,
    required String senderName,
    required String agreementId,
    required String agreementTitle,
  }) async {
    await sendNotificationToUser(
      phoneNumber: recipientPhone,
      title: '📄 New Agreement Received',
      body: '$senderName sent you an agreement: "$agreementTitle"',
      type: 'agreement_received',
      additionalData: {
        'agreementId': agreementId,
        'senderName': senderName,
        'action': 'view_agreement',
      },
    );
  }

  /// Notify user when their PIN is changed
  Future<void> notifyPinChanged({
    required String phoneNumber,
  }) async {
    await sendNotificationToUser(
      phoneNumber: phoneNumber,
      title: '🔐 PIN Changed',
      body: 'Your PIN was changed. If this wasn\'t you, secure your account now.',
      type: 'pin_changed',
      additionalData: {
        'action': 'security_alert',
        'timestamp': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Notify user when account is locked due to invalid attempts
  Future<void> notifyAccountLocked({
    required String phoneNumber,
    required int lockDurationMinutes,
  }) async {
    await sendNotificationToUser(
      phoneNumber: phoneNumber,
      title: '🔒 Account Temporarily Locked',
      body: 'Your account has been locked for $lockDurationMinutes minutes due to multiple invalid PIN attempts.',
      type: 'account_locked',
      additionalData: {
        'action': 'security_alert',
        'lockDuration': lockDurationMinutes,
        'timestamp': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Notify for sensitive information access
  Future<void> notifySensitiveAccess({
    required String phoneNumber,
    required String action,
    required String details,
  }) async {
    await sendNotificationToUser(
      phoneNumber: phoneNumber,
      title: '⚠️ Sensitive Information Access',
      body: 'Action: $action - $details',
      type: 'sensitive_info',
      additionalData: {
        'action': action,
        'details': details,
        'timestamp': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Notify when agreement status changes
  Future<void> notifyAgreementStatusChange({
    required String phoneNumber,
    required String agreementId,
    required String agreementTitle,
    required String newStatus,
  }) async {
    String title = '';
    String body = '';

    switch (newStatus) {
      case 'active':
        title = '✅ Agreement Accepted';
        body = 'Your agreement "$agreementTitle" has been accepted and is now active.';
        break;
      case 'completed':
        title = '🎉 Agreement Completed';
        body = 'The agreement "$agreementTitle" has been marked as completed.';
        break;
      case 'rejected':
        title = '❌ Agreement Rejected';
        body = 'Your agreement "$agreementTitle" was rejected.';
        break;
      default:
        title = '📄 Agreement Updated';
        body = 'Status changed to: $newStatus';
    }

    await sendNotificationToUser(
      phoneNumber: phoneNumber,
      title: title,
      body: body,
      type: 'agreement_status_changed',
      additionalData: {
        'agreementId': agreementId,
        'newStatus': newStatus,
        'action': 'view_agreement',
      },
    );
  }

  /// Notify user when their reported issue is resolved
  Future<void> notifyIssueResolved({
    required String reporterPhone,
    required String agreementId,
    required String issueCategory,
    String? agreementTitle,
  }) async {
    // Create a clear reference to the agreement
    final agreementRef = agreementTitle != null && agreementTitle.trim().isNotEmpty
        ? '"$agreementTitle"'
        : 'Agreement $agreementId';
    
    await sendNotificationToUser(
      phoneNumber: reporterPhone,
      title: '✅ Issue Resolved',
      body: 'Your issue on $agreementRef has been resolved by admin.',
      type: 'issue_resolved',
      additionalData: {
        'agreementId': agreementId,
        'issueCategory': issueCategory,
        'action': 'view_agreement',
      },
    );
  }

  /// Notify worker when client marks work as complete
  Future<void> notifyWorkMarkedComplete({
    required String workerPhone,
    required String agreementId,
    String? agreementTitle,
  }) async {
    final agreementRef = agreementTitle != null && agreementTitle.trim().isNotEmpty
        ? '"$agreementTitle"'
        : 'Agreement $agreementId';
    
    await sendNotificationToUser(
      phoneNumber: workerPhone,
      title: '✅ Work Marked Complete',
      body: 'Client marked work as complete on $agreementRef. Please confirm payment.',
      type: 'work_marked_complete',
      additionalData: {
        'agreementId': agreementId,
        'action': 'view_agreement',
      },
    );
  }

  /// Notify client when worker confirms payment received
  Future<void> notifyPaymentConfirmed({
    required String clientPhone,
    required String agreementId,
    String? agreementTitle,
  }) async {
    final agreementRef = agreementTitle != null && agreementTitle.trim().isNotEmpty
        ? '"$agreementTitle"'
        : 'Agreement $agreementId';
    
    await sendNotificationToUser(
      phoneNumber: clientPhone,
      title: '💰 Payment Confirmed',
      body: 'Worker confirmed payment received on $agreementRef.',
      type: 'payment_confirmed',
      additionalData: {
        'agreementId': agreementId,
        'action': 'view_agreement',
      },
    );
  }
}

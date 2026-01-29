import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:geolocator/geolocator.dart';
import 'package:open_filex/open_filex.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../models/agreement_wizard_data.dart';
import 'create_agreement_wizard.dart';
import 'profile_screen.dart';
import 'phone_entry_screen.dart';
import 'role_selection_screen.dart';
import '../widgets/location_permission_dialog.dart';
import '../widgets/notification_permission_dialog.dart';
import 'my_agreements_screen.dart';
import 'my_reported_issues_screen.dart';
import 'admin_pin_setup_screen.dart';
import 'admin_pin_verification_screen.dart';
import 'admin_dashboard_screen.dart';
import '../services/auth_service.dart';
import '../services/user_cache_service.dart';
import '../utils/device_metadata.dart';
import '../providers/agreements_provider.dart';

class HomeScreen extends StatefulWidget {
  final String phoneNumber;
  final bool showSuccessDialog;
  final Map<String, dynamic>? successDialogData;

  const HomeScreen({
    super.key,
    required this.phoneNumber,
    this.showSuccessDialog = false,
    this.successDialogData,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  UserModel? _userModel;
  int _logoTapCount = 0;
  DateTime? _lastLogoTap;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    
    // Show dialogs after screen builds
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Show success dialog if data provided
      if (widget.showSuccessDialog && widget.successDialogData != null) {
        _showSuccessDialog();
      }
      // Show permission dialogs (notification first, then location)
      _showPermissionDialogsIfNeeded();
    });
  }

  Future<void> _showPermissionDialogsIfNeeded() async {
    if (!mounted) return;

    try {
      // Step 1: Check and request notification permission FIRST
      final notificationPermission = await FirebaseMessaging.instance.getNotificationSettings();
      
      // Show dialog if permission is NOT already granted
      if (notificationPermission.authorizationStatus != AuthorizationStatus.authorized &&
          notificationPermission.authorizationStatus != AuthorizationStatus.provisional) {
        print('🔔 Showing notification permission dialog - current status: ${notificationPermission.authorizationStatus}');
        await showNotificationPermissionDialog(context);
      } else {
        print('✅ Notification permission already granted - skipping dialog');
      }

      // Step 2: Check and request location permission AFTER notification
      if (!mounted) return;
      final locationPermission = await Geolocator.checkPermission();
      
      // Only show dialog if permission is denied or not determined
      if (locationPermission == LocationPermission.denied || 
          locationPermission == LocationPermission.deniedForever) {
        await showLocationPermissionDialog(context);
      }
    } catch (e) {
      print('Error checking permissions: $e');
    }
  }

  Future<void> _loadUserData() async {
    try {
      // Load from cache first (instant!)
      final user = await UserCacheService.getUser(widget.phoneNumber);
      
      if (user != null && mounted) {
        setState(() {
          _userModel = user;
        });
      }
    } catch (e) {
      print('Error loading user data: $e');
    }
  }

  void _showSuccessDialog() {
    final data = widget.successDialogData!;
    final pdfPath = data['pdfPath'] as String;
    final userRoleString = data['userRole'] as String;
    final userRole = userRoleString.contains('serviceProvider') 
        ? AgreementRole.serviceProvider 
        : AgreementRole.client;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          LucideIcons.checkCircle,
          color: Colors.green,
          size: 48,
        ),
        title: const Text(
          'Agreement Created!',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // PDF Generated Info
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F9FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF2563EB).withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.fileText, size: 20, color: Color(0xFF2563EB)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'PDF agreement has been generated',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              
              // Important: Review Instructions
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.info, size: 18, color: Color(0xFFD97706)),
                        const SizedBox(width: 8),
                        const Text(
                          'PDF Shared Successfully',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'The PDF has been shared with the other party. Please review it yourself to verify all details are correct.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF78350F)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              
              // Legal Validity Notice
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFEF4444)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.alertCircle, size: 18, color: Color(0xFFDC2626)),
                        const SizedBox(width: 8),
                        const Text(
                          'Not Legally Valid Yet',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'This agreement is NOT legally binding until the other party:\n• Reviews and accepts the terms\n• Enters their 6-digit MPIN for verification',
                      style: TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await OpenFilex.open(pdfPath);
            },
            icon: const Icon(LucideIcons.eye),
            label: const Text('View PDF'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext); // Just close dialog
            },
            child: const Text('Done'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CreateAgreementWizard(
                    phoneNumber: widget.phoneNumber,
                    userRole: userRole,
                  ),
                ),
              );
            },
            icon: const Icon(LucideIcons.plus),
            label: const Text('Create Another'),
          ),
        ],
        actionsAlignment: MainAxisAlignment.spaceBetween,
      ),
    );
  }

  String _getInitials(String? name) {
    if (name == null || name.isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name[0].toUpperCase();
  }

  Future<void> _showLogoutDialog() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      // Clear login state
      await AuthService.logout();
      
      // Navigate to phone entry screen and clear all routes
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => const PhoneEntryScreen(),
        ),
        (route) => false,
      );
    }
  }

  bool _isAdmin() {
    const String ADMIN_PHONE = '8719803542';
    final normalized = widget.phoneNumber.replaceAll(RegExp(r'[^\d]'), '');
    final adminNormalized = ADMIN_PHONE.replaceAll(RegExp(r'[^\d]'), '');
    return normalized == adminNormalized || 
           normalized.endsWith(adminNormalized) ||
           adminNormalized.endsWith(normalized);
  }

  void _handleLogoTap() {
    if (!_isAdmin()) return; // Only works for admin phone

    final now = DateTime.now();
    
    // Reset counter if more than 2 seconds since last tap
    if (_lastLogoTap != null && now.difference(_lastLogoTap!).inSeconds > 2) {
      _logoTapCount = 0;
    }
    
    _lastLogoTap = now;
    _logoTapCount++;

    // Show subtle feedback
    if (_logoTapCount >= 5) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${7 - _logoTapCount} more taps...'),
          duration: const Duration(milliseconds: 500),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    // 7 taps = admin access
    if (_logoTapCount >= 7) {
      _logoTapCount = 0;
      _handleAdminDashboardAccess();
    }
  }

  Future<void> _handleAdminDashboardAccess() async {
    try {
      // Check if admin PIN is already set up
      final adminDoc = await FirebaseFirestore.instance
          .collection('admin_access')
          .doc(widget.phoneNumber)
          .get();

      if (!adminDoc.exists) {
        // First time - show PIN setup
        if (mounted) {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AdminPinSetupScreen(
                phoneNumber: widget.phoneNumber,
              ),
            ),
          );

          // If PIN was set up successfully, proceed to dashboard
          if (result == true && mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AdminDashboardScreen(
                  userPhone: widget.phoneNumber,
                ),
              ),
            );
          }
        }
      } else {
        // PIN exists - verify device binding
        final storedDeviceId = adminDoc.data()?['deviceId'] as String?;
        final currentDevice = await DeviceMetadata.capture();

        if (storedDeviceId != currentDevice.deviceId) {
          // Different device - deny access
          if (mounted) {
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: const Row(
                  children: [
                    Icon(LucideIcons.alertTriangle, color: Colors.red),
                    SizedBox(width: 12),
                    Flexible(child: Text('Access Denied')),
                  ],
                ),
                content: const Text(
                  'Admin access is bound to a different device. This feature can only be accessed from the authorized device.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('OK'),
                  ),
                ],
              ),
            );
          }
          return;
        }

        // Same device - verify PIN
        if (mounted) {
          final verified = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AdminPinVerificationScreen(
                phoneNumber: widget.phoneNumber,
              ),
            ),
          );

          // If PIN verified, proceed to dashboard
          if (verified == true && mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AdminDashboardScreen(
                  userPhone: widget.phoneNumber,
                ),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error accessing admin dashboard: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.8),
            border: Border(
              bottom: BorderSide(
                color: Colors.grey.shade200,
                width: 1,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                centerTitle: true,
                leading: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ProfileScreen(phoneNumber: widget.phoneNumber),
                        ),
                      ).then((_) => _loadUserData()); // Reload data when returning
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.black,
                          width: 2,
                        ),
                        image: _userModel?.profilePictureUrl != null
                            ? DecorationImage(
                                image: CachedNetworkImageProvider(
                                  _userModel!.profilePictureUrl!,
                                ),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: _userModel?.profilePictureUrl == null
                          ? Center(
                              child: Text(
                                _getInitials(_userModel?.legalName),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
                title: GestureDetector(
                  onTap: _handleLogoTap,
                  child: const Text(
                    'DigiKarar',
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                actions: [
                  PopupMenuButton<String>(
                    icon: const Icon(LucideIcons.moreVertical, color: Colors.black),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    offset: const Offset(0, 35),
                    constraints: const BoxConstraints(
                      minWidth: 180,
                    ),
                    onSelected: (value) {
                      switch (value) {
                        case 'profile':
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ProfileScreen(phoneNumber: widget.phoneNumber),
                            ),
                          ).then((_) => _loadUserData());
                          break;
                        case 'about':
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              title: const Text('About DigiKarar'),
                              content: const Text(
                                'DigiKarar - Digital Work Agreements\n\n'
                                'Version: 1.0.0 (MVP)\n\n'
                                'Create legally valid work agreements '
                                'for the informal sector.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          );
                          break;
                        case 'logout':
                          _showLogoutDialog();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'profile',
                        child: Row(
                          children: [
                            Icon(LucideIcons.user, size: 18),
                            SizedBox(width: 12),
                            Text('Profile'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'about',
                        child: Row(
                          children: [
                            Icon(LucideIcons.info, size: 18),
                            SizedBox(width: 12),
                            Text('About'),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'logout',
                        child: Row(
                          children: [
                            Icon(LucideIcons.logOut, size: 18, color: Colors.red),
                            SizedBox(width: 12),
                            Text(
                              'Logout',
                              style: TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Welcome message
              Text(
                _userModel?.legalName != null && _userModel!.legalName!.isNotEmpty
                    ? 'Let\'s Secure Your Work, ${_userModel!.legalName!.split(' ')[0]}! 🚀'
                    : 'Let\'s Secure Your Work! 🚀',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Create legally valid agreements in minutes and protect your hard work.',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 32),

              // Create Agreement Card
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => RoleSelectionScreen(
                        phoneNumber: widget.phoneNumber,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          LucideIcons.filePlus,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Create New Agreement',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Start a new legally valid work agreement',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // My Agreements Card
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ChangeNotifierProvider(
                        create: (_) => AgreementsProvider(userPhone: widget.phoneNumber),
                        child: MyAgreementsScreen(
                          phoneNumber: widget.phoneNumber,
                        ),
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          LucideIcons.fileText,
                          color: Colors.grey.shade700,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'My Agreements',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'View all your agreements',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        LucideIcons.chevronRight,
                        color: Colors.grey.shade400,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // My Reports Card
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MyReportedIssuesScreen(
                        phoneNumber: widget.phoneNumber,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          LucideIcons.alertCircle,
                          color: Colors.orange.shade700,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'My Reports',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'View reported agreement issues',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        LucideIcons.chevronRight,
                        color: Colors.grey.shade400,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Info box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.shield,
                      color: Colors.blue.shade700,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Legally compliant agreements under Indian law (IT Act 2000, BSA 2023)',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

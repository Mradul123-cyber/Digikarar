import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../models/user_model.dart';
import '../utils/security_utils.dart';
import '../widgets/pin_input_widget.dart';
import '../services/notification_service.dart';

class MpinVerificationScreen extends StatefulWidget {
  final String phoneNumber;
  final String title;
  final String subtitle;

  const MpinVerificationScreen({
    super.key,
    required this.phoneNumber,
    this.title = 'Enter Your PIN',
    this.subtitle = 'Authenticate to continue',
  });

  @override
  State<MpinVerificationScreen> createState() => _MpinVerificationScreenState();
}

class _MpinVerificationScreenState extends State<MpinVerificationScreen> {
  String _errorMessage = '';
  bool _isLoading = false;
  UserModel? _userModel;
  final GlobalKey<State<PinInputWidget>> _pinWidgetKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
          .get();

      if (doc.exists) {
        setState(() {
          _userModel = UserModel.fromFirestore(doc.id, doc.data()!);
        });

        // Check if account is locked
        if (_userModel!.isLocked) {
          setState(() {
            _errorMessage =
                'Account locked. Try again in ${_userModel!.remainingLockMinutes} minutes';
          });
        }
      } else {
        setState(() {
          _errorMessage = 'User not found. Please set up PIN first.';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load user data';
      });
      print('Error loading user data: $e');
    }
  }

  Future<void> _verifyPin(String enteredPin) async {
    if (_userModel == null) {
      setState(() {
        _errorMessage = 'User data not loaded';
      });
      return;
    }

    // Check if account is locked
    if (_userModel!.isLocked) {
      setState(() {
        _errorMessage =
            'Account locked. Try again in ${_userModel!.remainingLockMinutes} minutes';
      });
      _clearPinAfterDelay();
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      // Verify device ID
      final currentDeviceId = await SecurityUtils.getDeviceId();
      if (currentDeviceId != _userModel!.deviceId) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Device mismatch. Please use the registered device.';
        });
        _clearPinAfterDelay();
        return;
      }

      // Verify PIN
      final isValid = SecurityUtils.verifyPin(
        enteredPin,
        _userModel!.pinHash,
        widget.phoneNumber,
        currentDeviceId,
      );

      if (isValid) {
        // PIN correct - reset failed attempts and update last login
        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.phoneNumber)
            .update({
          'failedAttempts': 0,
          'lockedUntil': null,
          'lastLoginAt': DateTime.now().toIso8601String(),
        });

        // Return success
        if (mounted) {
          Navigator.of(context).pop(true);
        }
      } else {
        // PIN incorrect - increment failed attempts
        final newFailedAttempts = _userModel!.failedAttempts + 1;
        final Map<String, dynamic> updateData = {
          'failedAttempts': newFailedAttempts,
        };

        // Lock account after 3 failed attempts
        if (newFailedAttempts >= 3) {
          final lockUntil = DateTime.now().add(const Duration(minutes: 30));
          updateData['lockedUntil'] = lockUntil.toIso8601String();
          
          // Send account lockout notification
          try {
            await NotificationService().notifyAccountLocked(
              phoneNumber: widget.phoneNumber,
              lockDurationMinutes: 30,
            );
            print('✅ Account lockout notification sent');
          } catch (e) {
            print('⚠️ Could not send account lockout notification: $e');
            // Non-critical, continue even if notification fails
          }
          
          setState(() {
            _errorMessage = 'Too many failed attempts. Account locked for 30 minutes.';
          });
        } else {
          setState(() {
            _errorMessage =
                'Incorrect PIN. ${3 - newFailedAttempts} attempt(s) remaining';
          });
        }

        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.phoneNumber)
            .update(updateData);

        // Reload user data
        await _loadUserData();

        setState(() {
          _isLoading = false;
        });

        _clearPinAfterDelay();
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Verification failed. Please try again.';
      });
      print('Error verifying PIN: $e');
      _clearPinAfterDelay();
    }
  }

  void _clearPinAfterDelay() {
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        // Force rebuild to clear PIN input
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isAccountLocked = _userModel?.isLocked ?? false;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(LucideIcons.x, color: Colors.black),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: _userModel == null && _errorMessage.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                child: Column(
                  children: [
                    const SizedBox(height: 24), // Reduced top spacing

                    // Title (no icon)
                    Text(
                      isAccountLocked ? 'Account Locked' : widget.title,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Subtitle
                    Text(
                      isAccountLocked
                          ? 'Try again in ${_userModel!.remainingLockMinutes} minutes'
                          : widget.subtitle,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24), // Reduced spacing

                    // PIN Input
                    if (!isAccountLocked)
                      PinInputWidget(
                        key: _pinWidgetKey,
                        onCompleted: _verifyPin,
                        isError: _errorMessage.isNotEmpty,
                        errorMessage: _errorMessage,
                        enabled: !_isLoading && !isAccountLocked,
                        infoWidget: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.amber.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.shieldAlert,
                                color: Colors.amber.shade700,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Account will lock for 30 minutes after 3 failed attempts',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    
                    // Bottom spacing instead of Spacer to prevent overflow
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
    );
  }
}

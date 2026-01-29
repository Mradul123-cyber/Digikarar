import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'mpin_setup_screen.dart';
import 'mpin_verification_screen.dart';
import 'profile_setup_screen.dart';
import 'home_screen.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';

/// Phone number entry screen - First screen user sees
/// TODO: Add SMS OTP verification before proceeding to PIN
class PhoneEntryScreen extends StatefulWidget {
  const PhoneEntryScreen({super.key});

  @override
  State<PhoneEntryScreen> createState() => _PhoneEntryScreenState();
}

class _PhoneEntryScreenState extends State<PhoneEntryScreen> {
  String _phoneNumber = '';
  String _fullPhoneNumber = '';
  bool _isPhoneValid = false;
  bool _isLoading = false;
  String _errorMessage = '';

  void _onPhoneChanged(String fullNumber, String phoneNumber, bool isValid) {
    setState(() {
      _phoneNumber = phoneNumber;
      _fullPhoneNumber = fullNumber;
      _isPhoneValid = isValid;
      _errorMessage = '';
    });
  }

  Future<void> _onContinue() async {
    FocusScope.of(context).unfocus(); // Dismiss keyboard

    if (!_isPhoneValid) {
      setState(() {
        _errorMessage = 'Please enter a valid phone number';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      // TODO: Add SMS OTP verification here
      // For now, we directly check if user exists in Firestore

      // Check if user exists in Firestore
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_phoneNumber)
          .get();

      if (!mounted) return;

      if (userDoc.exists) {
        // Existing user - go to PIN verification
        final verified = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (context) => MpinVerificationScreen(
              phoneNumber: _phoneNumber,
              title: 'Welcome Back!',
              subtitle: 'Enter your PIN to continue',
            ),
          ),
        );


        if (verified == true && mounted) {
          // PIN verified - check if profile is completed
          final userData = userDoc.data() as Map<String, dynamic>?;
          final profileCompleted = userData?['profileCompleted'] as bool? ?? false;
          
          if (!profileCompleted) {
            // Profile not completed - redirect to profile setup
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => ProfileSetupScreen(
                  phoneNumber: _phoneNumber,
                  onComplete: () async {
                    // Profile setup complete - save login state
                    await AuthService.saveLoginState(_phoneNumber);
                    
                    // Save FCM token for push notifications
                    final notificationService = NotificationService();
                    if (notificationService.fcmToken != null) {
                      await notificationService.updateUserToken(
                        _phoneNumber,
                        notificationService.fcmToken!,
                      );
                      print('✅ FCM token saved for user: $_phoneNumber');
                    }
                    
                    // Go to home screen and clear all routes
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(
                        builder: (context) => HomeScreen(phoneNumber: _phoneNumber),
                      ),
                      (route) => false,
                    );
                  },
                ),
              ),
            );
          } else {
            // Profile completed - save login state and go to home
            await AuthService.saveLoginState(_phoneNumber);
            
            // Save FCM token for push notifications
            final notificationService = NotificationService();
            if (notificationService.fcmToken != null) {
              await notificationService.updateUserToken(
                _phoneNumber,
                notificationService.fcmToken!,
              );
              print('✅ FCM token saved for user: $_phoneNumber');
            }
            
            // Go to home screen and clear all previous routes
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (context) => HomeScreen(phoneNumber: _phoneNumber),
              ),
              (route) => false, // Remove all previous routes
            );
          }
        } else {
          setState(() {
            _isLoading = false;
          });
        }
      } else {
        // New user - go to PIN setup, then profile setup
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MpinSetupScreen(
              phoneNumber: _phoneNumber,
              onSetupComplete: () {
                // PIN setup complete - go to profile setup
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ProfileSetupScreen(
                      phoneNumber: _phoneNumber,
                      onComplete: () async {
                        // Profile setup complete - save login state
                        await AuthService.saveLoginState(_phoneNumber);
                        
                        // Save FCM token for push notifications
                        final notificationService = NotificationService();
                        if (notificationService.fcmToken != null) {
                          await notificationService.updateUserToken(
                            _phoneNumber,
                            notificationService.fcmToken!,
                          );
                          print('✅ FCM token saved for new user: $_phoneNumber');
                        }
                        
                        // Go to home screen and clear all routes
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (context) => HomeScreen(phoneNumber: _phoneNumber),
                          ),
                          (route) => false, // Remove all previous routes
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _isLoading = false;
            });
          }
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to verify phone number. Please try again.';
      });
      print('Error checking user: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        onTap: () {
          FocusScope.of(context).unfocus();
        },
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top content (scrollable if needed)
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 40),

                      // Logo/Icon
                      Center(
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.fileText,
                    size: 64,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Title
              const Text(
                'Welcome to DigiKarar',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),

              // Subtitle
              const Text(
                'Create legally valid work agreements in minutes',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                  fontWeight: FontWeight.normal,
                ),
                textAlign: TextAlign.center,
              ),
                    ],
                  ),
                ),
              ),

              // Phone input section (fixed at bottom, visible when keyboard opens)
              const Text(
                'Enter your phone number',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),

              IntlPhoneField(
                decoration: InputDecoration(
                  hintText: 'Phone Number',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFF2563EB),
                      width: 2,
                    ),
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF9FAFB),
                  errorText: _errorMessage.isNotEmpty ? _errorMessage : null,
                ),
                initialCountryCode: 'IN',
                onChanged: (phone) {
                  // Safely validate phone number
                  bool isValid = false;
                  try {
                    isValid = phone.number.isNotEmpty && phone.isValidNumber();
                  } catch (e) {
                    // If validation throws exception (incomplete number), mark as invalid
                    isValid = false;
                  }

                  _onPhoneChanged(
                    phone.completeNumber,
                    phone.number,
                    isValid,
                  );
                },
              ),

              const SizedBox(height: 16),

              // Continue button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: (_isLoading || !_isPhoneValid) ? null : _onContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    disabledBackgroundColor: Colors.grey.shade300,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Continue',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 16),

              // Privacy notice
              const Text(
                'By continuing, you agree to our Terms of Service and Privacy Policy',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

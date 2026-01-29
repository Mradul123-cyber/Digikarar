import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../models/user_model.dart';
import '../utils/security_utils.dart';
import '../widgets/pin_input_widget.dart';

class MpinSetupScreen extends StatefulWidget {
  final String phoneNumber;
  final VoidCallback onSetupComplete;

  const MpinSetupScreen({
    super.key,
    required this.phoneNumber,
    required this.onSetupComplete,
  });

  @override
  State<MpinSetupScreen> createState() => _MpinSetupScreenState();
}

class _MpinSetupScreenState extends State<MpinSetupScreen> {
  String _step = 'set'; // 'set' or 'confirm'
  String _firstPin = '';
  String _confirmPin = '';
  String _errorMessage = '';
  String _strengthMessage = '';
  bool _isLoading = false;
  final GlobalKey<State<PinInputWidget>> _pinWidgetKey = GlobalKey();

  void _onPinEntered(String pin) {
    if (_step == 'set') {
      // First PIN entry
      setState(() {
        _firstPin = pin;
        _strengthMessage = SecurityUtils.getPinStrengthMessage(pin);

        if (SecurityUtils.isWeakPin(pin)) {
          _errorMessage = _strengthMessage;
          // Don't auto-clear - let user see the message and manually clear
          // The error will be cleared when user starts typing again (via onChanged)
        } else {
          _errorMessage = '';
          // Move to confirmation step and clear PIN input
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted) {
              setState(() {
                _step = 'confirm';
              });
              // Clear the PIN input for confirmation step
              if (_pinWidgetKey.currentState != null) {
                (_pinWidgetKey.currentState as dynamic).clearPin();
              }
            }
          });
        }
      });
    } else {
      // Confirmation PIN entry
      setState(() {
        _confirmPin = pin;
      });

      if (pin == _firstPin) {
        // PINs match - save to Firestore
        _savePinToFirestore();
      } else {
        // PINs don't match - just show error and clear boxes
        setState(() {
          _errorMessage = 'PINs do not match. Try again.';
        });
        // Don't auto-navigate back, let user clear and retry
        // Error will be cleared when user starts typing again
      }
    }
  }

  void _onPinChanged(String pin) {
    // Clear error and reset if user starts typing after error
    if (_errorMessage.isNotEmpty) {
      setState(() {
        _errorMessage = '';
        if (_step == 'set') {
          _firstPin = '';
        } else {
          _confirmPin = '';
        }
        // Clear the PIN input
        Future.microtask(() {
          if (mounted && _pinWidgetKey.currentState != null) {
            (_pinWidgetKey.currentState as dynamic).clearPin();
          }
        });
      });
    }
    
    if (_step == 'set' && pin.length == 6) {
      setState(() {
        _strengthMessage = SecurityUtils.getPinStrengthMessage(pin);
      });
    }
  }

  Future<void> _savePinToFirestore() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Get device information
      final deviceId = await SecurityUtils.getDeviceId();
      final deviceModel = await SecurityUtils.getDeviceModel();
      final osVersion = await SecurityUtils.getOsVersion();

      // Hash the PIN with salt (including device ID)
      final salt = SecurityUtils.generateSalt(widget.phoneNumber, deviceId);
      final pinHash = SecurityUtils.hashPin(_firstPin, salt);

      // Create user model
      final now = DateTime.now();
      final userModel = UserModel(
        userId: widget.phoneNumber, // Use phone as document ID
        phoneNumber: widget.phoneNumber,
        pinHash: pinHash,
        deviceId: deviceId,
        deviceModel: deviceModel,
        osVersion: osVersion,
        createdAt: now,
        lastLoginAt: now,
        failedAttempts: 0,
        lockedUntil: null,
        isActive: true,
      );

      // Save to Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
          .set(userModel.toFirestore());

      // Show success and navigate
      if (mounted) {
        _showSuccessDialog();
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to save PIN. Please try again.';
      });
      print('Error saving PIN: $e');
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                LucideIcons.check,
                color: Colors.green,
                size: 48,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'PIN Set Successfully!',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your 6-digit PIN has been created',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onSetupComplete();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Continue',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: _step == 'confirm'
            ? IconButton(
                icon: const Icon(LucideIcons.arrowLeft, color: Colors.black),
                onPressed: () {
                  setState(() {
                    _step = 'set';
                    _confirmPin = '';
                    _errorMessage = '';
                  });
                },
              )
            : null,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  children: [
                    const SizedBox(height: 16),

                    // Title
                    Text(
                      _step == 'set' ? 'Set Your PIN' : 'Confirm Your PIN',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Subtitle
                    Text(
                      _step == 'set'
                          ? 'Create a 6-digit PIN to secure your account'
                          : 'Re-enter your PIN to confirm',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),

                    // PIN Input
                    PinInputWidget(
                      key: _pinWidgetKey,
                      onCompleted: _onPinEntered,
                      onChanged: _onPinChanged,
                      isError: _errorMessage.isNotEmpty,
                      errorMessage: _errorMessage,
                      infoWidget: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.info,
                              color: Colors.blue.shade700,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Never share your PIN with anyone. Keep it secret to secure your agreements',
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
                  ],
                ),
              ),
            ),
    );
  }
}

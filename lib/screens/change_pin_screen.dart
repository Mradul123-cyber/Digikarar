import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../models/user_model.dart';
import '../utils/security_utils.dart';
import '../widgets/pin_input_widget.dart';
import '../services/notification_service.dart';

class ChangePinScreen extends StatefulWidget {
  final String phoneNumber;

  const ChangePinScreen({
    super.key,
    required this.phoneNumber,
  });

  @override
  State<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends State<ChangePinScreen> {
  final GlobalKey _pinWidgetKey = GlobalKey();
  
  String _step = 'verify'; // verify -> new -> confirm
  String _currentPin = '';
  String _newPin = '';
  String _confirmPin = '';
  String _errorMessage = '';
  String _strengthMessage = '';
  bool _isLoading = false;
  UserModel? _userModel;
  int _failedAttempts = 0;
  static const int _maxAttempts = 3;
  bool _isLocked = false;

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

      if (doc.exists && mounted) {
        final data = doc.data()!;
        final userModel = UserModel.fromFirestore(doc.id, data);
        
        // Check if change PIN is locked
        final changePinLockedUntil = data['changePinLockedUntil'] as String?;
        final changePinAttempts = data['changePinFailedAttempts'] as int? ?? 0;

        if (changePinLockedUntil != null) {
          final lockUntil = DateTime.parse(changePinLockedUntil);
          if (DateTime.now().isBefore(lockUntil)) {
            // Still locked
            final remainingMinutes = lockUntil.difference(DateTime.now()).inMinutes;
            setState(() {
              _isLocked = true;
              _errorMessage = 'Too many failed attempts. Try again in $remainingMinutes minute(s).';
            });
          } else {
            // Lock expired - reset attempts
            await _resetFailedAttempts();
          }
        }

        setState(() {
          _userModel = userModel;
          _failedAttempts = changePinAttempts;
        });
      }
    } catch (e) {
      print('Error loading user data: $e');
    }
  }

  Future<void> _resetFailedAttempts() async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
          .update({
        'changePinFailedAttempts': 0,
        'changePinLockedUntil': FieldValue.delete(),
      });
      
      setState(() {
        _failedAttempts = 0;
        _isLocked = false;
      });
    } catch (e) {
      print('Error resetting failed attempts: $e');
    }
  }

  void _onPinEntered(String pin) {
    setState(() {
      _errorMessage = '';
      _strengthMessage = '';
    });

    if (_step == 'verify') {
      _verifyCurrentPin(pin);
    } else if (_step == 'new') {
      setState(() {
        _newPin = pin;
        
        // Check PIN strength
        if (SecurityUtils.isWeakPin(pin)) {
          _strengthMessage = SecurityUtils.getPinStrengthMessage(pin);
          _errorMessage = _strengthMessage;
        } else {
          _errorMessage = '';
          // Move to confirmation step
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted) {
              setState(() {
                _step = 'confirm';
              });
              // Clear PIN input
              if (_pinWidgetKey.currentState != null) {
                (_pinWidgetKey.currentState as dynamic).clearPin();
              }
            }
          });
        }
      });
    } else if (_step == 'confirm') {
      setState(() {
        _confirmPin = pin;
      });

      if (_newPin == _confirmPin) {
        _updatePin();
      } else {
        setState(() {
          _errorMessage = 'PINs do not match. Please try again.';
        });
      }
    }
  }

  void _onPinChanged(String pin) {
    // Clear error when user starts typing again
    if (_errorMessage.isNotEmpty) {
      setState(() {
        _errorMessage = '';
        if (_step == 'new') {
          _newPin = '';
        } else if (_step == 'confirm') {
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

    // Show strength message for new PIN (only if weak)
    if (_step == 'new' && pin.length == 6) {
      if (SecurityUtils.isWeakPin(pin)) {
        setState(() {
          _strengthMessage = SecurityUtils.getPinStrengthMessage(pin);
        });
      } else {
        // Clear strength message for strong PIN
        setState(() {
          _strengthMessage = '';
        });
      }
    }
  }

  Future<void> _verifyCurrentPin(String pin) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final deviceId = await SecurityUtils.getDeviceId();
      final salt = SecurityUtils.generateSalt(widget.phoneNumber, deviceId);
      final pinHash = SecurityUtils.hashPin(pin, salt);
      
      if (pinHash == _userModel?.pinHash) {
        // Current PIN verified - reset failed attempts and proceed
        await _resetFailedAttempts();
        
        setState(() {
          _isLoading = false;
          _step = 'new';
          _currentPin = pin;
        });
        
        // Clear PIN input
        if (_pinWidgetKey.currentState != null) {
          (_pinWidgetKey.currentState as dynamic).clearPin();
        }
      } else {
        // Incorrect PIN - increment and persist failed attempts
        _failedAttempts++;
        
        if (_failedAttempts >= _maxAttempts) {
          // Max attempts reached - lock for 15 minutes
          final lockUntil = DateTime.now().add(const Duration(minutes: 15));
          
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.phoneNumber)
              .update({
            'changePinFailedAttempts': _failedAttempts,
            'changePinLockedUntil': lockUntil.toIso8601String(),
          });

          setState(() {
            _isLoading = false;
            _isLocked = true;
            _errorMessage = 'Too many failed attempts. Locked for 15 minutes.';
          });
        } else {
          // Update failed attempts in Firestore
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.phoneNumber)
              .update({
            'changePinFailedAttempts': _failedAttempts,
          });

          setState(() {
            _isLoading = false;
          });

          // Show remaining attempts
          final remaining = _maxAttempts - _failedAttempts;
          setState(() {
            _errorMessage = 'Incorrect PIN. $remaining attempt(s) remaining';
          });
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Verification failed. Please try again.';
      });
      print('Error verifying PIN: $e');
    }
  }

  Future<void> _updatePin() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final deviceId = await SecurityUtils.getDeviceId();
      final salt = SecurityUtils.generateSalt(widget.phoneNumber, deviceId);
      final newPinHash = SecurityUtils.hashPin(_newPin, salt);

      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
          .update({
        'pinHash': newPinHash,
      });

      // Send security notification
      try {
        await NotificationService().notifyPinChanged(
          phoneNumber: widget.phoneNumber,
        );
        print('✅ PIN change notification sent');
      } catch (e) {
        print('⚠️ Could not send PIN change notification: $e');
        // Non-critical, continue even if notification fails
      }

      if (mounted) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PIN changed successfully!'),
            backgroundColor: Colors.green,
          ),
        );

        // Navigate back
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to update PIN. Please try again.';
      });
      print('Error updating PIN: $e');
    }
  }

  String _getTitle() {
    switch (_step) {
      case 'verify':
        return 'Verify Current PIN';
      case 'new':
        return 'Set New PIN';
      case 'confirm':
        return 'Confirm New PIN';
      default:
        return 'Change PIN';
    }
  }

  String _getSubtitle() {
    switch (_step) {
      case 'verify':
        return 'Enter your current PIN to continue';
      case 'new':
        return 'Enter your new 6-digit PIN';
      case 'confirm':
        return 'Re-enter your new PIN to confirm';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Change PIN',
          style: TextStyle(color: Colors.black),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            children: [
              const SizedBox(height: 32),

              // Title
              Text(
                _getTitle(),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),

              // Subtitle
              Text(
                _getSubtitle(),
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // PIN Input with info box
              PinInputWidget(
                key: _pinWidgetKey,
                onCompleted: _onPinEntered,
                onChanged: _onPinChanged,
                isError: _errorMessage.isNotEmpty,
                errorMessage: _errorMessage,
                enabled: !_isLoading && !_isLocked,
                infoWidget: _isLocked
                    ? Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.lock,
                              color: Colors.red.shade700,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'PIN change is locked for 15 minutes due to multiple failed attempts',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.red.shade900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _step == 'verify' 
                              ? Colors.blue.shade50 
                              : Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _step == 'verify' 
                                ? Colors.blue.shade200 
                                : Colors.amber.shade200,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _step == 'verify' 
                                  ? LucideIcons.shieldCheck 
                                  : LucideIcons.shieldAlert,
                              color: _step == 'verify' 
                                  ? Colors.blue.shade700 
                                  : Colors.amber.shade700,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _step == 'verify'
                                    ? 'Enter your current PIN. You have 3 attempts.'
                                    : 'Choose a strong PIN that you haven\'t used before',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: _step == 'verify' 
                                      ? Colors.blue.shade900 
                                      : Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

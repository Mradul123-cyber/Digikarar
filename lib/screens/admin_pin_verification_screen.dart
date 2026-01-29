import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';

class AdminPinVerificationScreen extends StatefulWidget {
  final String phoneNumber;

  const AdminPinVerificationScreen({
    super.key,
    required this.phoneNumber,
  });

  @override
  State<AdminPinVerificationScreen> createState() => _AdminPinVerificationScreenState();
}

class _AdminPinVerificationScreenState extends State<AdminPinVerificationScreen> {
  final _pinController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePin = true;
  int _attemptCount = 0;
  static const int _maxAttempts = 3;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  String _hashPin(String pin) {
    final bytes = utf8.encode(pin);
    final hash = sha256.convert(bytes);
    return hash.toString();
  }

  Future<void> _verifyPin() async {
    final pin = _pinController.text.trim();

    if (pin.isEmpty) {
      _showError('Please enter your PIN');
      return;
    }

    if (pin.length != 6) {
      _showError('PIN must be 6 digits');
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Get stored PIN hash from Firestore
      final doc = await FirebaseFirestore.instance
          .collection('admin_access')
          .doc(widget.phoneNumber)
          .get();

      if (!doc.exists) {
        setState(() => _isLoading = false);
        _showError('Admin access not configured');
        return;
      }

      final storedPinHash = doc.data()?['pinHash'] as String?;
      final enteredPinHash = _hashPin(pin);

      if (storedPinHash == enteredPinHash) {
        // PIN correct - update last access
        await FirebaseFirestore.instance
            .collection('admin_access')
            .doc(widget.phoneNumber)
            .update({
          'lastAccess': FieldValue.serverTimestamp(),
        });

        if (mounted) {
          Navigator.pop(context, true); // Return success
        }
      } else {
        // PIN incorrect
        _attemptCount++;
        setState(() => _isLoading = false);
        _pinController.clear();

        if (_attemptCount >= _maxAttempts) {
          _showError('Too many failed attempts. Access blocked.');
          await Future.delayed(const Duration(seconds: 2));
          if (mounted) {
            Navigator.pop(context, false);
          }
        } else {
          _showError('Incorrect PIN. ${_maxAttempts - _attemptCount} attempts remaining');
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showError('Error verifying PIN: $e');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF2563EB),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Admin Verification',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Lock Icon
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.shieldCheck,
                  size: 64,
                  color: Color(0xFF2563EB),
                ),
              ),

              const SizedBox(height: 32),

              // Title
              const Text(
                'Enter Admin PIN',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),

              const SizedBox(height: 12),

              // Subtitle
              Text(
                'Enter your 6-digit PIN to access the Admin Dashboard',
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 40),

              // PIN Input
              TextField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: _obscurePin,
                autofocus: true,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 16,
                ),
                decoration: InputDecoration(
                  hintText: '● ● ● ● ● ●',
                  hintStyle: TextStyle(
                    color: Colors.grey[300],
                    letterSpacing: 16,
                  ),
                  counterText: '',
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePin ? LucideIcons.eyeOff : LucideIcons.eye),
                    onPressed: () => setState(() => _obscurePin = !_obscurePin),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2),
                  ),
                ),
                onSubmitted: (_) => _verifyPin(),
              ),

              const SizedBox(height: 32),

              // Verify Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _verifyPin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Verify PIN',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 16),

              // Attempts remaining
              if (_attemptCount > 0)
                Text(
                  '${_maxAttempts - _attemptCount} attempts remaining',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.orange[700],
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

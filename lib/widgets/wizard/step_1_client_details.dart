import 'package:flutter/material.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../models/agreement_wizard_data.dart';
import '../../utils/indian_cities.dart';
import '../../utils/text_validators.dart';
import 'chat_question.dart';

class Step1ClientDetails extends StatefulWidget {
  final AgreementWizardData wizardData;
  final TextEditingController nameController;
  final TextEditingController phoneController;
  final Function(String) onPhoneChanged;
  final VoidCallback onUpdate;
  final AgreementRole userRole;
  final String userPhone; // User's own phone number

  const Step1ClientDetails({
    super.key,
    required this.wizardData,
    required this.nameController,
    required this.phoneController,
    required this.onPhoneChanged,
    required this.onUpdate,
    required this.userRole,
    required this.userPhone,
  });

  @override
  State<Step1ClientDetails> createState() => _Step1ClientDetailsState();
}

class _Step1ClientDetailsState extends State<Step1ClientDetails> {
  final TextEditingController _addressController = TextEditingController();
  String? _addressError;

  late String _otherPartyLabel;
  late String _otherPartyTitle;
  late String _question;

  @override
  void initState() {
    super.initState();
    // Initialize controllers if data exists
    if (widget.wizardData.clientAddress.isNotEmpty) {
      _addressController.text = widget.wizardData.clientAddress;
    }

    _updateLabels();
  }

  void _updateLabels() {
    if (widget.userRole == AgreementRole.serviceProvider) {
      // User is Worker, creating for Client
      _question = "Who's your Client?";
      _otherPartyTitle = "Client Name";
      _otherPartyLabel = "Enter client name";
    } else {
      // User is Client, creating for Service Provider
      _question = "Who's your Service Provider?";
      _otherPartyTitle = "Service Provider Name";
      _otherPartyLabel = "Enter service provider name";
    }
  }

  String normalizePhone(String phone) {
    String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.startsWith('91') && digits.length > 10) {
      digits = digits.substring(2);
    }
    return digits;
  }

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Dismiss keyboard when tapping outside
        FocusScope.of(context).unfocus();
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          ChatQuestion(
            question: _question,
            subtitle: "We'll send them a notification about this agreement",
            icon: LucideIcons.user,
          ),
          const SizedBox(height: 24),

          // Info message about auto-fill
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F9FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF2563EB).withOpacity(0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(LucideIcons.sparkles, size: 20, color: Color(0xFF2563EB)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Just enter their phone number! Their name and location will automatically load from their profile when they accept.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[800],
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Phone Number
          const Text(
            'Phone Number *',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          IntlPhoneField(
            controller: widget.phoneController,
            decoration: InputDecoration(
              hintText: '9999999999',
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
                borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.red),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.red, width: 2),
              ),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              counterText: '',
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            initialCountryCode: 'IN',
            validator: (phone) {
              if (phone == null || phone.number.isEmpty) {
                return 'Phone number is required';
              }
              
              // Check if user entered their own number
              final userNormalized = normalizePhone(widget.userPhone);
              final enteredNormalized = normalizePhone(phone.number);
              
              if (userNormalized == enteredNormalized) {
                return 'Cannot create agreement with yourself';
              }
              
              try {
                if (!phone.isValidNumber()) {
                  return 'Invalid phone number';
                }
              } catch (e) {
                // isValidNumber throws while typing incomplete number
                return null;
              }
              
              return null;
            },
            onChanged: (phone) {
              widget.wizardData.clientPhone = phone.number;
              widget.wizardData.fullPhoneNumber = phone.completeNumber;

              try {
                // Check own number
                final userNormalized = normalizePhone(widget.userPhone);
                final enteredNormalized = normalizePhone(phone.number);
                
                widget.wizardData.isPhoneValid = phone.number.isNotEmpty && 
                    phone.isValidNumber() && 
                    userNormalized != enteredNormalized;
              } catch (e) {
                widget.wizardData.isPhoneValid = false;
              }

              widget.onPhoneChanged(phone.completeNumber);
              widget.onUpdate();
            },
          ),
          const SizedBox(height: 20),

          // Address Field (Optional)
          const Text(
            'Street Address (Optional)',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _addressController,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'e.g., Building No. 5, MG Road',
              errorText: _addressError,
              errorMaxLines: 2,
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
                borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.red),
              ),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            onChanged: (value) {
              // Validate for emojis
              if (value.isNotEmpty && TextValidators.containsEmoji(value)) {
                setState(() {
                  _addressError = 'Address cannot contain emojis';
                });
                widget.wizardData.hasAddressError = true;
              } else {
                setState(() {
                  _addressError = null;
                });
                widget.wizardData.hasAddressError = false;
              }
              widget.wizardData.clientAddress = value;
            },
          ),
          const SizedBox(height: 16),

          // Helper text
          Text(
            '💡 Tip: Adding address makes the agreement more legally robust',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 24),
        ],
        ),
      ),
    );
  }
}

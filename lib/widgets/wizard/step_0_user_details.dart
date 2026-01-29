import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../models/agreement_wizard_data.dart';
import 'chat_question.dart';

class Step0UserDetails extends StatefulWidget {
  final AgreementWizardData wizardData;
  final VoidCallback onUpdate;
  final String legalName; // User's legal name (read-only)

  const Step0UserDetails({
    super.key,
    required this.wizardData,
    required this.onUpdate,
    required this.legalName,
  });

  @override
  State<Step0UserDetails> createState() => _Step0UserDetailsState();
}

class _Step0UserDetailsState extends State<Step0UserDetails> {
  final TextEditingController _addressController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _updateControllers();
  }

  @override
  void didUpdateWidget(Step0UserDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Update controllers if wizardData changed (e.g., profile loaded)
    if (oldWidget.wizardData.userAddress != widget.wizardData.userAddress) {
      _updateControllers();
    }
  }

  void _updateControllers() {
    // Always sync controllers with current wizardData
    // This ensures fields update correctly when creating another agreement
    if (widget.wizardData.userAddress.isNotEmpty) {
      _addressController.text = widget.wizardData.userAddress;
    }
  }

  String _buildLocationString() {
    final city = widget.wizardData.userCity;
    final state = widget.wizardData.userState;
    final pincode = widget.wizardData.userPincode;

    if (city.isNotEmpty && state.isNotEmpty && pincode.isNotEmpty) {
      return '$city, $state - $pincode';
    } else if (city.isNotEmpty || state.isNotEmpty || pincode.isNotEmpty) {
      // Partial data - show what we have
      final parts = <String>[];
      if (city.isNotEmpty) parts.add(city);
      if (state.isNotEmpty) parts.add(state);
      if (pincode.isNotEmpty) parts.add(pincode);
      return parts.join(', ');
    } else {
      return 'Not set in profile';
    }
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
            const ChatQuestion(
              question: "Your Details",
              subtitle: "Your details from profile will be used in the agreement",
              icon: LucideIcons.userCheck,
            ),
            const SizedBox(height: 32),

            // Legal Name (Locked/Read-only)
            const Text(
              'Your Legal Name (Locked)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD1D5DB)),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.lock,
                    size: 20,
                    color: Color(0xFF6B7280),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.legalName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF374151),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Verified',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Location (Locked/Read-only from profile)
            const Text(
              'Your Location (Locked)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD1D5DB)),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.mapPin,
                    size: 20,
                    color: Color(0xFF6B7280),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _buildLocationString(),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF374151),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'From Profile',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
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
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'e.g., 123 Main Street, Apartment 4B',
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(bottom: 40),
                  child: Icon(LucideIcons.home, size: 20),
                ),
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
                filled: true,
                fillColor: const Color(0xFFF9FAFB),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              onChanged: (value) {
                widget.wizardData.userAddress = value.trim();
              },
            ),
            const SizedBox(height: 16),

            // Helper text
            Text(
              '💡 Tip: Adding your address makes the agreement more legally robust',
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

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../models/agreement_wizard_data.dart';

class Step6Review extends StatelessWidget {
  final AgreementWizardData wizardData;
  final Function(int) onEdit;
  final AgreementRole userRole;
  final String userLegalName; // User's legal name
  final String userPhone; // User's phone number

  const Step6Review({
    super.key,
    required this.wizardData,
    required this.onEdit,
    required this.userRole,
    required this.userLegalName,
    required this.userPhone,
  });

  Widget build(BuildContext context) {
    
    final otherPartyTitle = userRole == AgreementRole.serviceProvider 
        ? 'Client Details' 
        : 'Service Provider Details';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Review Agreement',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Please review all details before creating the agreement',
            style: TextStyle(
              fontSize: 16,
              color: Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 32),

          // YOUR Details Card (Step 0)
          _buildReviewCard(
            title: 'Your Details',
            icon: LucideIcons.userCheck,
            onEdit: () => onEdit(0), // Step 0: User Details
            children: [
              _buildReviewRow('Name', userLegalName), // Show user's legal name
              _buildReviewRow('Phone', '+91-$userPhone'), // Show user's phone with prefix
              _buildReviewRow('Location', _buildLocationString(
                wizardData.userCity,
                wizardData.userState,
                wizardData.userPincode,
              )),
              if (wizardData.userAddress.isNotEmpty)
                _buildReviewRow('Street Address', wizardData.userAddress),
            ],
          ),
          const SizedBox(height: 16),

          // Other Party Details Card (Step 1)
          _buildReviewCard(
            title: otherPartyTitle,
            icon: LucideIcons.user,
            onEdit: () => onEdit(1), // Step 1: Other Party Details
            children: [
              _buildReviewRow('Name', wizardData.clientName.isEmpty ? 'Will auto-fetch' : wizardData.clientName),
              _buildReviewRow('Phone', wizardData.fullPhoneNumber.replaceFirst('+91', '+91-')),
              _buildReviewRow('Location', _buildLocationString(
                wizardData.clientCity,
                wizardData.clientState,
                wizardData.clientPincode,
              )),
              if (wizardData.clientAddress.isNotEmpty)
                _buildReviewRow('Street Address', wizardData.clientAddress),
            ],
          ),
          const SizedBox(height: 16),

          // Job Details Card (Step 2)
          _buildReviewCard(
            title: 'Job Details',
            icon: LucideIcons.briefcase,
            onEdit: () => onEdit(2), // Step 2: Job Details
            children: [
              if (wizardData.agreementTitle.trim().isNotEmpty)
                _buildReviewRow('Agreement Title', wizardData.agreementTitle),
              _buildReviewRow('Description', wizardData.jobDescription),
              _buildReviewRow(
                'Expected Completion',
                wizardData.completionDate != null
                    ? DateFormat('MMMM dd, yyyy').format(wizardData.completionDate!)
                    : 'Within reasonable time',
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Scope of Work Card (Step 3)
          _buildReviewCard(
            title: 'Scope of Work',
            icon: LucideIcons.checkSquare,
            onEdit: () => onEdit(3), // Step 3: Scope of Work
            children: [
              _buildReviewRow(
                'Includes',
                wizardData.getScopeList().join(', '),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Payment Details Card (Step 4)
          _buildReviewCard(
            title: 'Payment Details',
            icon: LucideIcons.indianRupee,
            onEdit: () => onEdit(4), // Step 4: Payment Details
            children: [
              _buildReviewRow('Total Amount', '₹${wizardData.totalAmount}'),
              _buildReviewRow(
                'Payment Type',
                wizardData.paymentType == 'full'
                    ? 'Full Payment on Completion'
                    : wizardData.paymentType == 'advance'
                        ? 'Advance + Balance'
                        : 'Custom Payment Plan',
              ),
              if (wizardData.paymentType == 'advance' && wizardData.advanceAmount != null) ...[
                _buildReviewRow('Advance Amount', '₹${wizardData.advanceAmount}'),
                _buildReviewRow(
                  'Balance',
                  '₹${(wizardData.totalAmount ?? 0) - (wizardData.advanceAmount ?? 0)}',
                ),
              ],
              if (wizardData.paymentType == 'custom' && wizardData.paymentMilestones.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${wizardData.paymentMilestones.length} Payment Milestones:',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF166534),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...wizardData.paymentMilestones.map((milestone) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '• ${milestone.name}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF166534),
                                  ),
                                ),
                              ),
                              Text(
                                '₹${milestone.amount}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF166534),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),

          // Photos Card (Step 5)
          _buildReviewCard(
            title: 'Photos',
            icon: LucideIcons.camera,
            onEdit: () => onEdit(5), // Step 5: Photos
            children: [
              if (wizardData.photos.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 80,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: wizardData.photos.length,
                    itemBuilder: (context, index) {
                      return Container(
                        width: 80,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          image: DecorationImage(
                            image: FileImage(File(wizardData.photos[index].path)),
                            fit: BoxFit.cover,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ] else
                _buildReviewRow('Photos', 'No photos added'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard({
    required String title,
    required IconData icon,
    required VoidCallback onEdit,
    required List<Widget> children,
  }) {
    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: const Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: const Row(
                    children: [
                      Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(
                        LucideIcons.chevronRight,
                        size: 16,
                        color: Color(0xFF2563EB),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildReviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF6B7280),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _buildLocationString(String city, String state, String pincode) {
    if (city.isNotEmpty && state.isNotEmpty && pincode.isNotEmpty) {
      return '$city, $state - $pincode';
    } else if (city.isEmpty && state.isEmpty && pincode.isEmpty) {
      return 'Will auto-fetch from profile';
    } else {
      // Partial data - show what we have
      final parts = <String>[];
      if (city.isNotEmpty) parts.add(city);
      if (state.isNotEmpty) parts.add(state);
      if (pincode.isNotEmpty) parts.add(pincode);
      return parts.join(', ');
    }
  }
}

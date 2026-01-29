import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../services/notification_service.dart';

/// Shows a custom dialog explaining why notification permission is needed
/// Returns true if permission granted, false otherwise
Future<bool> showNotificationPermissionDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(LucideIcons.bell, color: Color(0xFFEA580C), size: 28),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Stay Updated',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Main explanation
            const Text(
              'DigiKarar needs to send you notifications for important agreement updates and security alerts.',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),

            // Why we need it section
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFEA580C).withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        LucideIcons.bellRing,
                        color: const Color(0xFFEA580C),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'What You\'ll Get Notified About:',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFC2410C),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildBulletPoint('New agreements sent to you'),
                  _buildBulletPoint('Agreement acceptance/rejection updates'),
                  _buildBulletPoint('Work completion confirmations'),
                  _buildBulletPoint('Payment status updates'),
                  _buildBulletPoint('Security alerts (PIN changes, account locks)'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Benefits section
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF22C55E).withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        LucideIcons.checkCircle,
                        color: const Color(0xFF16A34A),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Why This Matters:',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF166534),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildBulletPoint('Never miss important agreement updates'),
                  _buildBulletPoint('Get instant alerts for security issues'),
                  _buildBulletPoint('Stay informed about payment status'),
                  _buildBulletPoint('Respond quickly to new agreements'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Privacy note
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF2563EB).withOpacity(0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    LucideIcons.info,
                    color: const Color(0xFF2563EB),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'We\'ll only send you important notifications related to your agreements. No spam or promotional messages.',
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFF1E40AF),
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Not Now'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFEA580C),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
          icon: const Icon(LucideIcons.check, size: 18),
          label: const Text('Allow Notifications'),
        ),
      ],
      actionsAlignment: MainAxisAlignment.spaceBetween,
    ),
  );

  // If user clicked "Allow Notifications", request permission from system
  if (result == true && context.mounted) {
    try {
      // Use NotificationService to request permission and get FCM token
      final granted = await NotificationService().requestPermission();
      return granted;
              
    } catch (e) {
      print('Error requesting notification permission: $e');
      return false;
    }
  }

  return false;
}

Widget _buildBulletPoint(String text) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '• ',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              height: 1.3,
            ),
          ),
        ),
      ],
    ),
  );
}

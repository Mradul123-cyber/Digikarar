import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:geolocator/geolocator.dart';

/// Shows a custom dialog explaining why location permission is needed
/// Returns true if permission granted, false otherwise
Future<bool> showLocationPermissionDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(LucideIcons.mapPin, color: Color(0xFF2563EB), size: 28),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Location Permission',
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
              'DigiKarar needs access to your location to strengthen your legal agreements.',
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
                color: const Color(0xFFF0F9FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF2563EB).withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        LucideIcons.shield,
                        color: const Color(0xFF2563EB),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Why We Need This:',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E40AF),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildBulletPoint('Legal Evidence: GPS location is court-admissible evidence under BSA 2023 (Section 63)'),
                  _buildBulletPoint('Prevent Fraud: Verifies both parties were present when creating agreement'),
                  _buildBulletPoint('Dispute Resolution: Proves where the agreement was made'),
                  _buildBulletPoint('Jurisdiction: Helps establish legal court jurisdiction'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Privacy section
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
                        LucideIcons.lock,
                        color: const Color(0xFF16A34A),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Your Privacy is Protected:',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF166534),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildBulletPoint('Location is captured ONLY when creating agreements'),
                  _buildBulletPoint('Never tracked or monitored continuously'),
                  _buildBulletPoint('Stored securely in encrypted database'),
                  _buildBulletPoint('You can deny permission and still use the app'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Note
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    LucideIcons.info,
                    color: const Color(0xFFCA8A04),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Note: If you deny permission, your agreements will still be valid but may have limited evidence strength in case of disputes.',
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFF854D0E),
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
            backgroundColor: const Color(0xFF2563EB),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
          icon: const Icon(LucideIcons.check, size: 18),
          label: const Text('Allow Location'),
        ),
      ],
      actionsAlignment: MainAxisAlignment.spaceBetween,
    ),
  );

  // If user clicked "Allow Location", request permission from system
  if (result == true && context.mounted) {
    try {
      // Request permission - this will show SYSTEM dialog
      // If location services are disabled, the system will prompt user to enable them
      LocationPermission permission = await Geolocator.requestPermission();
      
      // Return true if permission granted
      return permission == LocationPermission.whileInUse || 
             permission == LocationPermission.always;
             
    } catch (e) {
      print('Error requesting location permission: $e');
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

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';

class BlockedNumbersScreen extends StatefulWidget {
  final String userPhone;

  const BlockedNumbersScreen({
    super.key,
    required this.userPhone,
  });

  @override
  State<BlockedNumbersScreen> createState() => _BlockedNumbersScreenState();
}

class _BlockedNumbersScreenState extends State<BlockedNumbersScreen> {
  bool _isLoading = false;

  Future<void> _addBlockedNumber() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const _AddBlockDialog(),
    );

    if (result == null) return;

    setState(() => _isLoading = true);

    try {
      final phoneToBlock = result['phone'] as String;
      final reason = result['reason'] as String;
      final note = result['note'] as String?;

      // Normalize phone numbers for comparison
      String normalizePhone(String phone) {
        String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
        if (digits.startsWith('91') && digits.length > 10) {
          digits = digits.substring(2);
        }
        return digits;
      }

      final userPhoneNormalized = normalizePhone(widget.userPhone);
      final phoneToBlockNormalized = normalizePhone(phoneToBlock);

      // Check if user is trying to block themselves
      if (userPhoneNormalized == phoneToBlockNormalized) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('You cannot block your own number'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Check if already blocked
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userPhone)
          .get();

      final blockedUsers = doc.data()?['blocked_users'] as Map<String, dynamic>? ?? {};

      if (blockedUsers.containsKey(phoneToBlock)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This number is already blocked')),
          );
        }
        return;
      }

      // Add to blocked list
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userPhone)
          .set({
        'blocked_users': {
          phoneToBlock: {
            'blockedAt': FieldValue.serverTimestamp(),
            'reason': reason,
            'note': note ?? '',
          }
        }
      }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Blocked $phoneToBlock'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _unblockNumber(String phone) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Unblock Number?'),
        content: Text('Unblock $phone?\n\nThey will be able to create agreements with you again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Unblock'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userPhone)
          .update({
        'blocked_users.$phone': FieldValue.delete(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unblocked $phone'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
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
          'Blocked Numbers',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.plus, color: Colors.white),
            onPressed: _isLoading ? null : _addBlockedNumber,
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(widget.userPhone)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(LucideIcons.alertCircle, size: 48, color: Colors.red.shade300),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading blocked numbers',
                    style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                  ),
                ],
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            );
          }

          final blockedUsers = snapshot.data?.data() as Map<String, dynamic>?;
          final blockedMap = blockedUsers?['blocked_users'] as Map<String, dynamic>? ?? {};

          if (blockedMap.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(LucideIcons.shield, size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text(
                    'No Blocked Numbers',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap + to block a number',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            );
          }

          final entries = blockedMap.entries.toList();

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final phone = entries[index].key;
              final data = entries[index].value as Map<String, dynamic>;
              final reason = data['reason'] ?? 'No reason';
              final note = data['note'] ?? '';
              final blockedAt = data['blockedAt'] as Timestamp?;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              LucideIcons.shield,
                              size: 20,
                              color: Colors.red.shade700,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  phone,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _getReasonLabel(reason),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (note.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          note,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(LucideIcons.clock, size: 12, color: Colors.grey[500]),
                          const SizedBox(width: 4),
                          Text(
                            blockedAt != null
                                ? 'Blocked ${DateFormat('MMM dd, yyyy').format(blockedAt.toDate())}'
                                : 'Recently blocked',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[600],
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => _unblockNumber(phone),
                            child: const Text('Unblock'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _getReasonLabel(String reason) {
    switch (reason) {
      case 'spam':
        return 'Spam/Unwanted Contact';
      case 'harassment':
        return 'Harassment';
      case 'fraud':
        return 'Fraud/Scam';
      case 'bad_experience':
        return 'Bad Work Experience';
      case 'payment_issues':
        return 'Payment Issues';
      case 'other':
        return 'Other';
      default:
        return reason;
    }
  }
}

// Add Block Dialog
class _AddBlockDialog extends StatefulWidget {
  const _AddBlockDialog();

  @override
  State<_AddBlockDialog> createState() => _AddBlockDialogState();
}

class _AddBlockDialogState extends State<_AddBlockDialog> {
  final _phoneController = TextEditingController();
  final _noteController = TextEditingController();
  String _selectedReason = 'spam';

  @override
  void dispose() {
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(LucideIcons.shield, color: Colors.red.shade700, size: 24),
          const SizedBox(width: 12),
          const Text('Block a Number'),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Phone Number', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                hintText: '871980XXXX',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Reason', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _selectedReason,
              isExpanded: true,
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              style: const TextStyle(fontSize: 13, color: Colors.black87),
              items: const [
                DropdownMenuItem(value: 'spam', child: Text('Spam/Unwanted')),
                DropdownMenuItem(value: 'harassment', child: Text('Harassment')),
                DropdownMenuItem(value: 'fraud', child: Text('Fraud/Scam')),
                DropdownMenuItem(value: 'bad_experience', child: Text('Bad Experience')),
                DropdownMenuItem(value: 'payment_issues', child: Text('Payment Issues')),
                DropdownMenuItem(value: 'other', child: Text('Other')),
              ],
              onChanged: (value) => setState(() => _selectedReason = value!),
            ),
            const SizedBox(height: 12),
            const Text('Note (Optional)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            TextField(
              controller: _noteController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Add any additional details...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final phone = _phoneController.text.trim();
            if (phone.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Please enter phone number')),
              );
              return;
            }

            Navigator.pop(context, {
              'phone': phone,
              'reason': _selectedReason,
              'note': _noteController.text.trim(),
            });
          },
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          child: const Text('Block Number'),
        ),
      ],
    );
  }
}

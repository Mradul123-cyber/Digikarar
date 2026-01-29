import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import '../services/notification_service.dart';

class AdminDashboardScreen extends StatefulWidget {
  final String userPhone;

  const AdminDashboardScreen({
    super.key,
    required this.userPhone,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  String _filterStatus = 'all'; // all, pending, resolved

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: const Color(0xFF2563EB),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Admin Dashboard',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
          // Stats Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collectionGroup('issues')
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const SizedBox(height: 80);
                }

                final totalIssues = snapshot.data!.docs.length;
                final pendingIssues = snapshot.data!.docs
                    .where((doc) => (doc.data() as Map)['status'] != 'resolved')
                    .length;
                final resolvedIssues = totalIssues - pendingIssues;

                return Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        icon: LucideIcons.alertCircle,
                        label: 'Total',
                        value: totalIssues.toString(),
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        icon: LucideIcons.clock,
                        label: 'Pending',
                        value: pendingIssues.toString(),
                        color: Colors.orange.shade100,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        icon: LucideIcons.checkCircle,
                        label: 'Resolved',
                        value: resolvedIssues.toString(),
                        color: Colors.green.shade100,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Filter Tabs
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _FilterChip(
                  label: 'All',
                  isSelected: _filterStatus == 'all',
                  onTap: () => setState(() => _filterStatus = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Pending',
                  isSelected: _filterStatus == 'pending',
                  onTap: () => setState(() => _filterStatus = 'pending'),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Resolved',
                  isSelected: _filterStatus == 'resolved',
                  onTap: () => setState(() => _filterStatus = 'resolved'),
                ),
              ],
            ),
          ),

          // Issues List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collectionGroup('issues')
                  .orderBy('reportedAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  print('Admin Dashboard Error: ${snapshot.error}');
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.alertCircle, size: 48, color: Colors.red.shade300),
                        const SizedBox(height: 16),
                        Text('Error loading issues', style: TextStyle(color: Colors.grey[600])),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            '${snapshot.error}',
                            style: TextStyle(fontSize: 12, color: Colors.red[400]),
                            textAlign: TextAlign.center,
                          ),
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

                var issues = snapshot.data!.docs;

                // Filter by status
                if (_filterStatus == 'pending') {
                  issues = issues.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return data['status'] != 'resolved';
                  }).toList();
                } else if (_filterStatus == 'resolved') {
                  issues = issues.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return data['status'] == 'resolved';
                  }).toList();
                }

                if (issues.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.inbox, size: 64, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text(
                          'No ${_filterStatus == 'all' ? '' : _filterStatus} issues',
                          style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: issues.length,
                  itemBuilder: (context, index) {
                    final issueDoc = issues[index];
                    final issueData = issueDoc.data() as Map<String, dynamic>;
                    final agreementId = issueDoc.reference.parent.parent?.id ?? 'Unknown';

                    return _IssueCard(
                      agreementId: agreementId,
                      issueData: issueData,
                      issueDoc: issueDoc,
                    );
                  },
                );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Stat Card Widget
class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, size: 24, color: const Color(0xFF2563EB)),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2563EB),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[700],
            ),
          ),
        ],
      ),
    );
  }
}

// Filter Chip Widget
class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2563EB) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF2563EB) : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected ? Colors.white : Colors.grey[700],
          ),
        ),
      ),
    );
  }
}

// Issue Card Widget
class _IssueCard extends StatelessWidget {
  final String agreementId;
  final Map<String, dynamic> issueData;
  final DocumentSnapshot issueDoc;

  const _IssueCard({
    required this.agreementId,
    required this.issueData,
    required this.issueDoc,
  });

  Future<void> _toggleStatus(BuildContext context) async {
    final currentStatus = issueData['status'] ?? 'pending';
    final newStatus = currentStatus == 'resolved' ? 'pending' : 'resolved';

    try {
      await issueDoc.reference.update({'status': newStatus});
      
      // Send notification when issue is resolved
      if (newStatus == 'resolved') {
        final reporterPhone = issueData['reportedBy'] as String?;
        final category = issueData['category'] ?? 'general';
        
        if (reporterPhone != null) {
          try {
            // Fetch agreement details to get the title
            String? agreementTitle;
            try {
              final agreementDoc = await FirebaseFirestore.instance
                  .collection('agreements')
                  .doc(agreementId)
                  .get();
              
              if (agreementDoc.exists) {
                agreementTitle = agreementDoc.data()?['agreementTitle'] as String?;
              }
            } catch (e) {
              print('⚠️ Could not fetch agreement title: $e');
            }
            
            await NotificationService().notifyIssueResolved(
              reporterPhone: reporterPhone,
              agreementId: agreementId,
              issueCategory: category,
              agreementTitle: agreementTitle,
            );
            print('✅ Issue resolved notification sent to: $reporterPhone');
          } catch (e) {
            print('⚠️ Could not send issue resolved notification: $e');
            // Non-critical, continue
          }
        }
      }
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Marked as $newStatus'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportedBy = issueData['reportedBy'] ?? 'Unknown';
    final category = issueData['category'] ?? 'No category';
    final description = issueData['description'] ?? 'No description';
    final reportedAt = issueData['reportedAt'] as Timestamp?;
    final status = issueData['status'] ?? 'pending';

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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: status == 'resolved' 
                                  ? Colors.green.shade50
                                  : Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              status.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: status == 'resolved'
                                    ? Colors.green.shade700
                                    : Colors.orange.shade700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'ID: $agreementId',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Reported by: $reportedBy',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    status == 'resolved' ? LucideIcons.checkCircle2 : LucideIcons.circle,
                    color: status == 'resolved' ? Colors.green : Colors.grey,
                    size: 20,
                  ),
                  onPressed: () => _toggleStatus(context),
                  tooltip: status == 'resolved' ? 'Mark as pending' : 'Mark as resolved',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.tag, size: 14, color: Colors.grey[600]),
                      const SizedBox(width: 6),
                      Text(
                        _getCategoryLabel(category),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[800],
                        ),
                      ),
                    ],
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[700],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (reportedAt != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(LucideIcons.clock, size: 12, color: Colors.grey[500]),
                  const SizedBox(width: 4),
                  Text(
                    DateFormat('MMM dd, yyyy • HH:mm').format(reportedAt.toDate()),
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _getCategoryLabel(String category) {
    switch (category) {
      case 'payment_issue':
        return 'Payment Issue';
      case 'quality_issue':
        return 'Quality Issue';
      case 'delay':
        return 'Delay';
      case 'breach':
        return 'Contract Breach';
      case 'other':
        return 'Other';
      default:
        return category;
    }
  }
}

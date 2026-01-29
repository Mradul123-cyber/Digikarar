import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'agreement_details_screen.dart';
import '../providers/agreements_provider.dart';

class MyAgreementsScreen extends StatefulWidget {
  final String phoneNumber;

  const MyAgreementsScreen({
    super.key,
    required this.phoneNumber,
  });

  @override
  State<MyAgreementsScreen> createState() => _MyAgreementsScreenState();
}

/// Wrapper to provide AgreementsProvider at the top
class _MyAgreementsScreenWrapper extends StatelessWidget {
  final String phoneNumber;

  const _MyAgreementsScreenWrapper({required this.phoneNumber});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AgreementsProvider(userPhone: phoneNumber),
      child: MyAgreementsScreen(phoneNumber: phoneNumber),
    );
  }
}

class _MyAgreementsScreenState extends State<MyAgreementsScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late TabController _pendingSubTabController;
  bool _isLoading = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  bool _showFilters = false;
  bool _showingArchived = false; // Track if showing archived agreements


  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this); // Back to 3 tabs
    _pendingSubTabController = TabController(length: 2, vsync: this);
    
    // Listen to tab changes to update the archive button visibility
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {}); // Rebuild to show/hide archive menu
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _pendingSubTabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshAgreements() async {
    // Provider automatically refreshes via its Firestore listener
    // This is just for the pull-to-refresh animation
    await context.read<AgreementsProvider>().refresh();
  }

  // Archive action handlers
  Future<void> _handleArchiveAction(String action) async {
    switch (action) {
      case 'archive_all':
        await _archiveCompletedAgreements(null);
        break;
      case 'archive_30':
        await _archiveCompletedAgreements(30);
        break;
      case 'archive_90':
        await _archiveCompletedAgreements(90);
        break;
    }
  }

  Future<void> _archiveCompletedAgreements(int? daysOld) async {
    // Get completed/rejected agreements
    final snapshot = await FirebaseFirestore.instance
        .collection('agreements')
        .where('status', whereIn: ['completed', 'rejected'])
        .get();

    // Filter by user involvement, not already archived by this user, and days
    final agreementsToArchive = snapshot.docs.where((doc) {
      final data = doc.data();
      
      String normalizePhone(String phone) {
        String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
        if (digits.startsWith('91') && digits.length > 10) {
          digits = digits.substring(2);
        }
        return digits;
      }
      
      // Check if already archived by this user
      final archivedBy = data['archivedBy'] as List<dynamic>?;
      final userPhone = normalizePhone(widget.phoneNumber);
      final alreadyArchivedByUser = archivedBy?.any((phone) {
        return normalizePhone(phone.toString()) == userPhone;
      }) ?? false;
      
      if (alreadyArchivedByUser) return false;
      
      // Check user involvement
      final workerPhone = data['worker']?['phone']?.toString() ?? '';
      final clientPhone = data['client']?['phone']?.toString() ?? '';
      
      final cleanWorkerPhone = normalizePhone(workerPhone);
      final cleanClientPhone = normalizePhone(clientPhone);
      
      if (cleanWorkerPhone != userPhone && cleanClientPhone != userPhone) {
        return false;
      }
      
      // Check date if daysOld specified
      if (daysOld != null) {
        final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
        if (createdAt != null) {
          final daysDiff = DateTime.now().difference(createdAt).inDays;
          return daysDiff >= daysOld;
        }
        return false;
      }
      
      return true;
    }).toList();

    if (agreementsToArchive.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(daysOld == null 
                ? 'No agreements to archive' 
                : 'No agreements older than $daysOld days'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(LucideIcons.archive, color: Color(0xFF2563EB)),
            SizedBox(width: 12),
            Flexible(
              child: Text('Archive Agreements'),
            ),
          ],
        ),
        content: Text(
          daysOld == null
              ? 'Archive all ${agreementsToArchive.length} completed/rejected agreements?'
              : 'Archive ${agreementsToArchive.length} agreements older than $daysOld days?',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
            ),
            child: const Text('Archive'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    // Archive agreements in batch (add user's phone to archivedBy array)
    final batch = FirebaseFirestore.instance.batch();
    for (var doc in agreementsToArchive) {
      batch.update(doc.reference, {
        'archivedBy': FieldValue.arrayUnion([widget.phoneNumber]),
      });
    }

    try {
      await batch.commit();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Archived ${agreementsToArchive.length} agreements'),
            backgroundColor: Colors.green,
            action: SnackBarAction(
              label: 'View',
              textColor: Colors.white,
              onPressed: () {
                setState(() {
                  _showingArchived = true;
                });
              },
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error archiving: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _archiveAgreement(String agreementId) async {
    try {
      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(agreementId)
          .update({
        'archivedBy': FieldValue.arrayUnion([widget.phoneNumber]),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Agreement archived'),
            backgroundColor: Colors.green,
            action: SnackBarAction(
              label: 'Undo',
              textColor: Colors.white,
              onPressed: () => _unarchiveAgreement(agreementId),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error archiving: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _unarchiveAgreement(String agreementId) async {
    try {
      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(agreementId)
          .update({
        'archivedBy': FieldValue.arrayRemove([widget.phoneNumber]),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Agreement unarchived'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error unarchiving: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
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
          onPressed: () {
            if (_showingArchived) {
              setState(() {
                _showingArchived = false;
              });
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          _showingArchived ? 'Archived Agreements' : 'My Agreements',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (!_showingArchived)
            IconButton(
              icon: const Icon(LucideIcons.search, color: Colors.white),
              onPressed: () {
                setState(() {
                  _showFilters = !_showFilters;
                  if (!_showFilters) {
                    _searchQuery = '';
                    _searchController.clear();
                  }
                });
              },
            ),
          // Archive Menu - only visible on Completed tab
          if (!_showingArchived && _tabController.index == 2) // Completed tab
            PopupMenuButton<String>(
              icon: const Icon(LucideIcons.archive, color: Colors.white),
              onSelected: (value) => _handleArchiveAction(value),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'archive_all',
                  child: Row(
                    children: [
                      Icon(LucideIcons.archiveRestore, size: 18),
                      SizedBox(width: 12),
                      Flexible(
                        child: Text('Archive All'),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'archive_30',
                  child: Row(
                    children: [
                      Icon(LucideIcons.calendar, size: 18),
                      SizedBox(width: 12),
                      Flexible(
                        child: Text('Archive 30+ Days Old'),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'archive_90',
                  child: Row(
                    children: [
                      Icon(LucideIcons.calendarRange, size: 18),
                      SizedBox(width: 12),
                      Flexible(
                        child: Text('Archive 90+ Days Old'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
        bottom: !_showingArchived ? TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          tabs: [
            Tab(
              child: _buildTabWithBadge('Pending'),
            ),
            const Tab(text: 'Active'),
            const Tab(text: 'Completed'),
          ],
        ) : null,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search Bar
            if (_showFilters)
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.grey[50],
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by title, ID, name, or amount...',
                    prefixIcon: const Icon(LucideIcons.search, size: 20),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 20),
                            onPressed: () {
                              setState(() {
                                _searchQuery = '';
                                _searchController.clear();
                              });
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value.toLowerCase();
                    });
                  },
                ),
              ),
            
            // Archived Banner - shows count and allows access to archived
            // Uses Provider - NO additional Firestore reads!
            if (!_showingArchived)
              _ArchivedBanner(
                onTap: () {
                  setState(() {
                    _showingArchived = true;
                  });
                },
              ),
            
            // Main Content - either TabBarView or Archived View
            Expanded(
              child: _showingArchived
                  ? _buildAgreementsList('archived')
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _buildAgreementsList('pending'),
                        _buildAgreementsList('active'),
                        _buildAgreementsList('completed'),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAgreementsList(String status) {
    // For completed tab, show both 'completed' and 'rejected'
    final bool isCompletedTab = status == 'completed';
    // For pending tab, we'll split into two categories
    final bool isPendingTab = status == 'pending';
    final bool isArchivedTab = status == 'archived';
    
    return Consumer<AgreementsProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const Center(
            child: CircularProgressIndicator(
              color: Color(0xFF2563EB),
            ),
          );
        }

        if (provider.error != null) {
          return _buildErrorState('Something went wrong. Please try again.');
        }

        // Get agreements from provider based on status
        List<Map<String, dynamic>> agreements;
        if (isArchivedTab) {
          agreements = provider.getArchivedAgreements();
        } else if (isCompletedTab) {
          agreements = provider.getCompletedAgreements();
        } else if (status == 'active') {
          agreements = provider.getActiveAgreements();
        } else if (status == 'pending') {
          agreements = provider.getPendingAgreements();
        } else {
          agreements = [];
        }

        if (agreements.isEmpty) {
          return _buildEmptyState(status);
        }

        // Apply search filter
        List<Map<String, dynamic>> filteredAgreements = agreements;
        if (_searchQuery.isNotEmpty) {
          filteredAgreements = agreements.where((data) {
            final agreementId = (data['agreementId'] ?? '').toString().toLowerCase();
            final agreementTitle = (data['agreementTitle'] ?? '').toString().toLowerCase();
            final workerName = (data['worker']?['name'] ?? '').toString().toLowerCase();
            final clientName = (data['client']?['name'] ?? '').toString().toLowerCase();
            final amount = (data['amount'] ?? 0).toString();
            
            return agreementId.contains(_searchQuery) ||
                   agreementTitle.contains(_searchQuery) ||
                   workerName.contains(_searchQuery) ||
                   clientName.contains(_searchQuery) ||
                   amount.contains(_searchQuery);
          }).toList();
        }

        if (filteredAgreements.isEmpty) {
          return _buildEmptyState(status);
        }

        // For pending tab, separate into two categories with sub-tabs
        if (isPendingTab) {
          // Normalize phone for comparison
          String normalizePhone(String phone) {
            String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
            if (digits.startsWith('91') && digits.length > 10) {
              digits = digits.substring(2);
            }
            return digits;
          }
          
          final userPhone = normalizePhone(widget.phoneNumber);
          
          // Split agreements
          final needsYourAction = filteredAgreements.where((data) {
            final creatorPhone = data['creatorPhone'] ?? '';
            final cleanCreatorPhone = normalizePhone(creatorPhone);
            // Agreements created by others (you need to accept)
            return cleanCreatorPhone != userPhone;
          }).toList();
          
          final waitingForOthers = filteredAgreements.where((data) {
            final creatorPhone = data['creatorPhone'] ?? '';
            final cleanCreatorPhone = normalizePhone(creatorPhone);
            // Agreements created by you (waiting for others to accept)
            return cleanCreatorPhone == userPhone;
          }).toList();

          return Column(
            children: [
              // Sub-tabs for Pending
              Container(
                color: Colors.grey[50],
                child: TabBar(
                  controller: _pendingSubTabController,
                  indicatorColor: const Color(0xFF2563EB),
                  indicatorWeight: 3,
                  labelColor: const Color(0xFF2563EB),
                  unselectedLabelColor: Colors.grey[600],
                  labelStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  tabs: [
                    Tab(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.inbox, size: 16),
                          const SizedBox(width: 6),
                          const Text('Received'),
                          if (needsYourAction.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.orange,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                needsYourAction.length.toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Tab(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.send, size: 16),
                          const SizedBox(width: 6),
                          const Text('Sent'),
                          if (waitingForOthers.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2563EB),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                waitingForOthers.length.toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              
              // Sub-tab content
              Expanded(
                child: TabBarView(
                  controller: _pendingSubTabController,
                  children: [
                    // Offers Received
                    _buildSubTabContent(
                      needsYourAction,
                      emptyIcon: LucideIcons.checkCircle,
                      emptyMessage: 'No Offers Received',
                      emptySubtitle: 'Agreements sent to you will appear here',
                    ),
                    
                    // Offers Sent
                    _buildSubTabContent(
                      waitingForOthers,
                      emptyIcon: LucideIcons.clock,
                      emptyMessage: 'No Offers Sent',
                      emptySubtitle: 'Agreements you send will appear here',
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        // For other tabs, show normal list
        return RefreshIndicator(
          onRefresh: _refreshAgreements,
          color: const Color(0xFF2563EB),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: filteredAgreements.length,
            itemBuilder: (context, index) {
              final data = filteredAgreements[index];
              final agreementStatus = data['status'] ?? '';
              final agreementId = data['agreementId'] ?? '';
              
              // Enable swipe on completed/rejected for archiving and on archived for unarchiving
              final canSwipe = (agreementStatus == 'completed' || agreementStatus == 'rejected') || isArchivedTab;
              
              if (canSwipe) {
                return Dismissible(
                  key: Key(agreementId),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: isArchivedTab ? Colors.blue : Colors.orange,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isArchivedTab ? LucideIcons.archiveRestore : LucideIcons.archive,
                          color: Colors.white,
                          size: 28,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isArchivedTab ? 'Unarchive' : 'Archive',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  confirmDismiss: (direction) async {
                    // Show confirmation dialog
                    return await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Row(
                          children: [
                            Icon(
                              isArchivedTab ? LucideIcons.archiveRestore : LucideIcons.archive,
                              color: const Color(0xFF2563EB),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(isArchivedTab ? 'Unarchive Agreement' : 'Archive Agreement'),
                            ),
                          ],
                        ),
                        content: Text(
                          isArchivedTab
                              ? 'Move this agreement back to the completed list?'
                              : 'Move this agreement to the archived list?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                            ),
                            child: Text(isArchivedTab ? 'Unarchive' : 'Archive'),
                          ),
                        ],
                      ),
                    );
                  },
                  onDismissed: (direction) {
                    if (isArchivedTab) {
                      _unarchiveAgreement(agreementId);
                    } else {
                      _archiveAgreement(agreementId);
                    }
                  },
                  child: _buildAgreementCard(data),
                );
              }
              
              return _buildAgreementCard(data);
            },
          ),
        );
      },
    );
  }

  Widget _buildSubTabContent(
    List<Map<String, dynamic>> agreements,
    {
    required IconData emptyIcon,
    required String emptyMessage,
    required String emptySubtitle,
  }) {
    if (agreements.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  emptyIcon,
                  size: 48,
                  color: Colors.grey[400],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                emptyMessage,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                emptySubtitle,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshAgreements,
      color: const Color(0xFF2563EB),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: agreements.length,
        itemBuilder: (context, index) {
          final data = agreements[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildAgreementCard(data),
          );
        },
      ),
    );
  }

  Widget _buildPendingCategoryHeader(String title, int count, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color.fromRGBO(
                  (color.red * 0.5).toInt(),
                  (color.green * 0.5).toInt(),
                  (color.blue * 0.5).toInt(),
                  1,
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              count.toString(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabWithBadge(String text) {
    // Read pending action count from provider - NO additional Firestore read!
    final count = context.select<AgreementsProvider, int>(
      (provider) => provider.getPendingActionCount(),
    );
        
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text),
        if (count > 0) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.orange,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              count.toString(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAgreementCard(Map<String, dynamic> agreement) {
    final agreementId = agreement['agreementId'] ?? 'N/A';
    final jobDescription = agreement['jobDescription'] ?? 'No description';
    final amount = agreement['amount'] ?? 0;
    final status = agreement['status'] ?? 'unknown';
    
    // Determine if user is worker or client
    final workerPhone = agreement['worker']?['phone']?.toString() ?? '';
    final clientPhone = agreement['client']?['phone']?.toString() ?? '';
    final workerName = agreement['worker']?['name'] ?? 'Unknown';
    final clientName = agreement['client']?['name'] ?? 'Unknown';
    
    // Normalize phone numbers for comparison
    String normalizePhone(String phone) {
      String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
      if (digits.startsWith('91') && digits.length > 10) {
        digits = digits.substring(2);
      }
      return digits;
    }
    
    final userPhone = normalizePhone(widget.phoneNumber);
    final cleanWorkerPhone = normalizePhone(workerPhone);
    final isWorker = cleanWorkerPhone == userPhone;
    
    // Use phone number if name is Unknown/null/empty
    final otherPartyName = isWorker 
        ? (clientName == 'Unknown' || clientName.isEmpty ? clientPhone : clientName)
        : (workerName == 'Unknown' || workerName.isEmpty ? workerPhone : workerName);
    final userRole = isWorker ? 'Service Provider' : 'Client';
    
    // Date handling - support both Firestore and cache
  DateTime? completionDate;
  final dateValue = agreement['completionDate'];
  if (dateValue != null) {
    if (dateValue is Timestamp) {
      completionDate = dateValue.toDate();
    } else if (dateValue is String) {
      try {
        completionDate = DateTime.parse(dateValue);
      } catch (e) {
        // Invalid date string
      }
    }
  }
  final dateStr = completionDate != null
      ? DateFormat('MMM dd, yyyy').format(completionDate)
      : 'Reasonable time';

    // Check if this agreement needs user's action
    final creatorPhone = agreement['creatorPhone'] ?? '';
    final cleanCreatorPhone = normalizePhone(creatorPhone);
    final needsUserAction = status == 'pending' && cleanCreatorPhone != userPhone;

    // Status color, icon, and label
    Color statusColor;
    IconData statusIcon;
    String statusLabel;
    
    if (needsUserAction) {
      // Show "Need Action" badge for all pending agreements sent to user
      statusColor = Colors.orange;
      statusIcon = LucideIcons.bellRing;
      statusLabel = 'NEED ACTION';
    } else {
      // Show normal status
      switch (status) {
        case 'pending':
          statusColor = Colors.blue;
          statusIcon = LucideIcons.clock;
          statusLabel = 'PENDING';
          break;
        case 'active':
          statusColor = Colors.blue;
          statusIcon = LucideIcons.activity;
          statusLabel = 'ACTIVE';
          break;
        case 'completed':
          statusColor = Colors.green;
          statusIcon = LucideIcons.checkCircle;
          statusLabel = 'COMPLETED';
          break;
        case 'rejected':
          statusColor = Colors.red;
          statusIcon = LucideIcons.xCircle;
          statusLabel = 'REJECTED';
          break;
        default:
          statusColor = Colors.grey;
          statusIcon = LucideIcons.fileText;
          statusLabel = status.toUpperCase();
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () async {
          // Mark as viewed when opened (for tab count tracking)
          if (needsUserAction) {
            final viewedBy = List<String>.from(agreement['viewedBy'] ?? []);
            if (!viewedBy.contains(widget.phoneNumber)) {
              try {
                await FirebaseFirestore.instance
                    .collection('agreements')
                    .doc(agreementId)
                    .update({
                  'viewedBy': FieldValue.arrayUnion([widget.phoneNumber]),
                });
              } catch (e) {
                print('Error marking as viewed: $e');
              }
            }
          }
          
          if (mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AgreementDetailsScreen(
                  agreementId: agreementId,
                  userPhone: widget.phoneNumber,
                ),
              ),
            );
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Agreement ID + Status Badge
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      LucideIcons.fileText,
                      size: 20,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          agreement['agreementTitle'] ?? agreementId,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (agreement['agreementTitle'] != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            agreementId,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusColor.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, size: 12, color: statusColor),
                        const SizedBox(width: 4),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Job Description
              Text(
                jobDescription.length > 60
                    ? '${jobDescription.substring(0, 60)}...'
                    : jobDescription,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),

              // Other Party Info
              Row(
                children: [
                  Icon(
                    LucideIcons.user,
                    size: 14,
                    color: Colors.grey[600],
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isWorker 
                          ? 'Client: $otherPartyName' 
                          : 'Service Provider: $otherPartyName',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Amount and Date
              Row(
                children: [
                  Text(
                    '₹${amount.toString()}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Icon(
                    LucideIcons.calendar,
                    size: 14,
                    color: Colors.grey[600],
                  ),
                  const SizedBox(width: 4),
                  Text(
                    dateStr,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: Colors.grey[400],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(String status) {
    String message;
    IconData icon;
    String subtitle;

    switch (status) {
      case 'pending':
        icon = LucideIcons.clock;
        message = 'No Pending Agreements';
        subtitle = 'Agreements awaiting acceptance will appear here';
        break;
      case 'active':
        icon = LucideIcons.activity;
        message = 'No Active Agreements';
        subtitle = 'Confirmed agreements in progress will appear here';
        break;
      case 'completed':
        icon = LucideIcons.checkCircle;
        message = 'No Completed Agreements';
        subtitle = 'Finished agreements will appear here';
        break;
      case 'archived':
        icon = LucideIcons.archive;
        message = 'No Archived Agreements';
        subtitle = 'Swipe left on completed agreements to archive them';
        break;
      default:
        icon = LucideIcons.fileText;
        message = 'No Agreements';
        subtitle = 'Your agreements will appear here';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 48,
                color: Colors.grey[400],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              message,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.alertCircle,
              size: 64,
              color: Colors.red[300],
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: const TextStyle(
                fontSize: 16,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _refreshAgreements,
              icon: const Icon(LucideIcons.refreshCw, size: 18),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Archived banner widget that reads from Provider
class _ArchivedBanner extends StatelessWidget {
  final VoidCallback onTap;

  const _ArchivedBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Read archived count from provider - NO additional Firestore read!
    final count = context.select<AgreementsProvider, int>(
      (provider) => provider.getArchivedCount(),
    );

    if (count == 0) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF2563EB).withOpacity(0.1),
            const Color(0xFF1E40AF).withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF2563EB).withOpacity(0.3),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    LucideIcons.archive,
                    color: Color(0xFF2563EB),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Archived Agreements',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                      Text(
                        '$count ${count == 1 ? 'agreement' : 'agreements'} archived',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  LucideIcons.chevronRight,
                  color: Color(0xFF2563EB),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

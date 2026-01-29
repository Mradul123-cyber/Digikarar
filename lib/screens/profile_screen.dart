import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/user_model.dart';
import '../services/image_upload_service.dart';
import '../services/pincode_service.dart';
import 'mpin_verification_screen.dart';
import 'phone_entry_screen.dart';
import 'change_pin_screen.dart';
import 'my_reported_issues_screen.dart';
import 'blocked_numbers_screen.dart';
import '../services/user_cache_service.dart';
import '../services/agreement_cache_service.dart';

class ProfileScreen extends StatefulWidget {
  final String phoneNumber;

  const ProfileScreen({
    super.key,
    required this.phoneNumber,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with WidgetsBindingObserver {
  UserModel? _userModel;
  bool _isLoading = true;
  bool _phoneVisible = false;
  int _agreementCount = 0;
  bool _agreementsExpanded = false;
  Map<String, int> _agreementsByStatus = {
    'pending': 0,
    'active': 0,
    'completed': 0,
    'rejected': 0,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUserData();
    _loadAgreementCount();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh when app comes to foreground (e.g., after creating agreement)
    if (state == AppLifecycleState.resumed) {
      print('🔄 App resumed - refreshing profile data');
      _refreshAgreementCounts();
    }
  }

  Future<void> _loadUserData() async {
    try {
      // Try to load from cache first (instant!)
      print('📱 Loading user profile for: ${widget.phoneNumber}');
      
      final user = await UserCacheService.getUser(widget.phoneNumber);
      
      if (user != null && mounted) {
        setState(() {
          _userModel = user;
          _isLoading = false;
        });
        print('✅ Profile loaded from cache');
      } else if (mounted) {
        setState(() {
          _isLoading = false;
        });
        print('⚠️ No cached profile found');
      }
    } catch (e) {
      print('❌ Error loading user data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  /// Force refresh profile from Firestore
  Future<void> _refreshUserData({bool showSnackbar = true}) async {
    try {
      print('🔄 Force refreshing profile...');
      
      final user = await UserCacheService.refreshUser(widget.phoneNumber);
      
      if (user != null && mounted) {
        setState(() {
          _userModel = user;
        });
        
        if (showSnackbar) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile updated!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
        print('✅ Profile refreshed from Firestore');
      }
    } catch (e) {
      print('❌ Error refreshing profile: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error refreshing profile: $e')),
        );
      }
    }
  }

  Future<void> _loadAgreementCount() async {
    try {
      // Load from cache FIRST - instant display!
      final counts = await AgreementCacheService.getAgreementCounts(widget.phoneNumber);
      
      if (mounted) {
        setState(() {
          _agreementCount = counts['total'] ?? 0;
          _agreementsByStatus = {
            'pending': counts['pending'] ?? 0,
            'active': counts['active'] ?? 0,
            'completed': counts['completed'] ?? 0,
            'rejected': counts['rejected'] ?? 0,
          };
        });
        print('✅ Agreement counts loaded from cache: $_agreementCount total');
      }

      // ALWAYS refresh in background to get latest data
      // This ensures counts are always up-to-date after creating/receiving agreements
      _refreshAgreementCountsInBackground();
      
    } catch (e) {
      print('❌ Error loading agreement counts: $e');
    }
  }

  Future<void> _refreshData() async {
    // Refresh both user data and agreement counts
    await Future.wait([
      _refreshUserData(),
      _refreshAgreementCounts(),
    ]);
  }

  Future<void> _refreshAgreementCounts() async {
    try {
      print('🔄 Refreshing agreement counts...');
      await AgreementCacheService.refreshAgreements(widget.phoneNumber);
      await _loadAgreementCount();
    } catch (e) {
      print('❌ Error refreshing agreement counts: $e');
    }
  }

  /// Silently refresh in background without showing loading state
  void _refreshAgreementCountsInBackground() {
    Future.microtask(() async {
      try {
        await AgreementCacheService.refreshAgreements(widget.phoneNumber);
        
        // Update UI with fresh counts
        final counts = await AgreementCacheService.getAgreementCounts(widget.phoneNumber);
        
        if (mounted) {
          setState(() {
            _agreementCount = counts['total'] ?? 0;
            _agreementsByStatus = {
              'pending': counts['pending'] ?? 0,
              'active': counts['active'] ?? 0,
              'completed': counts['completed'] ?? 0,
              'rejected': counts['rejected'] ?? 0,
            };
          });
          print('🔄 Background refresh completed: $_agreementCount agreements');
        }
      } catch (e) {
        print('⚠️ Background refresh failed: $e');
        // Silent fail - user still sees cached data
      }
    });
  }

  Future<void> _togglePhoneVisibility() async {
    if (_phoneVisible) {
      // Hide phone
      setState(() {
        _phoneVisible = false;
      });
    } else {
      // Show phone - require PIN verification
      final verified = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => MpinVerificationScreen(
            phoneNumber: widget.phoneNumber,
            title: 'Verify PIN',
            subtitle: 'Enter PIN to view phone number',
          ),
        ),
      );

      if (verified == true && mounted) {
        setState(() {
          _phoneVisible = true;
        });
      }
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      // Navigate to phone entry screen and clear all routes
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => const PhoneEntryScreen(),
        ),
        (route) => false,
      );
    }
  }

  Future<void> _uploadProfilePicture() async {
    // Show selection dialog
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Choose Image Source'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(LucideIcons.camera),
              title: const Text('Camera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(LucideIcons.image),
              title: const Text('Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    try {
      // Show loading
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(
            child: CircularProgressIndicator(),
          ),
        );
      }

      final imageService = ImageUploadService();

      // Pick image
      final imageFile = await imageService.pickImage(source: source);
      if (imageFile == null) {
        if (mounted) Navigator.pop(context); // Close loading
        return;
      }

      // Upload to Firebase Storage
      final downloadUrl = await imageService.uploadProfilePicture(
        imageFile: imageFile,
        userId: widget.phoneNumber,
      );

      if (downloadUrl == null) {
        if (mounted) {
          Navigator.pop(context); // Close loading
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to upload image')),
          );
        }
        return;
      }

      // Update Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
          .update({'profilePictureUrl': downloadUrl});

      // Reload user data
      await _loadUserData();

      if (mounted) {
        Navigator.pop(context); // Close loading
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile picture updated!')),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Close loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
      print('Error uploading profile picture: $e');
    }
  }

  String _getInitials(String? name) {
    if (name == null || name.isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name[0].toUpperCase();
  }

  String _maskPhoneNumber(String phone) {
    if (phone.length <= 5) return phone;
    final visible = phone.substring(phone.length - 5);
    return '+91 ●●●●● $visible';
  }

  String _buildLocationString() {
    final city = _userModel?.city;
    final state = _userModel?.state;
    final pincode = _userModel?.pincode;

    if (city != null && state != null && pincode != null) {
      return '$city, $state - $pincode';
    } else if (city != null || state != null || pincode != null) {
      // Partial data - show what we have
      final parts = <String>[];
      if (city != null) parts.add(city);
      if (state != null) parts.add(state);
      if (pincode != null) parts.add(pincode);
      return parts.join(', ');
    } else {
      return 'Not set';
    }
  }

  Future<void> _editLocation() async {
    final pincodeController = TextEditingController(text: _userModel?.pincode ?? '');
    final cityController = TextEditingController(text: _userModel?.city ?? '');
    final addressController = TextEditingController(text: _userModel?.address ?? '');
    String? selectedState = _userModel?.state;
    List<PostalArea> availablePincodes = [];
    bool showPincodeOptions = false;
    bool isLookingUp = false;

    Future<void> lookupPincode(String pincode, StateSetter setState) async {
      if (pincode.length != 6) return;
      
      setState(() => isLookingUp = true);

      try {
        final postalInfo = await PincodeService.lookupByPincode(pincode);
        
        if (postalInfo != null) {
          setState(() {
            cityController.text = postalInfo.city;
            selectedState = postalInfo.state;
            isLookingUp = false;
            availablePincodes = [];
            showPincodeOptions = false;
          });
        } else {
          setState(() => isLookingUp = false);
        }
      } catch (e) {
        setState(() => isLookingUp = false);
      }
    }

    Future<void> searchPincodesByCityState(StateSetter setState) async {
      if (cityController.text.trim().isEmpty || selectedState == null) return;

      setState(() => isLookingUp = true);

      try {
        final pincodes = await PincodeService.searchByCity(cityController.text.trim());
        final statePincodes = pincodes.where((p) => p.state == selectedState).toList();
        
        setState(() {
          availablePincodes = statePincodes;
          isLookingUp = false;
          
          if (statePincodes.length == 1) {
            pincodeController.text = statePincodes.first.pincode;
            showPincodeOptions = false;
          } else if (statePincodes.length > 1) {
            showPincodeOptions = true;
          }
        });
      } catch (e) {
        setState(() => isLookingUp = false);
      }
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(LucideIcons.mapPin, color: Color(0xFF2563EB), size: 24),
              SizedBox(width: 8),
              Text('Edit Location'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // PIN Code
                const Text('PIN Code *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: pincodeController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    hintText: 'Enter 6-digit PIN',
                    counterText: '',
                    suffixIcon: isLookingUp
                        ? const Padding(
                            padding: EdgeInsets.all(12.0),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : pincodeController.text.length == 6
                            ? const Icon(LucideIcons.checkCircle, color: Colors.green, size: 20)
                            : null,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  onChanged: (value) {
                    if (value.length == 6) {
                      lookupPincode(value, setState);
                    }
                  },
                ),
                const SizedBox(height: 16),

                // State
                const Text('State *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: selectedState,
                  isExpanded: true,
                  decoration: InputDecoration(
                    hintText: 'Select state',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  items: PincodeService.getIndianStates().map((state) {
                    return DropdownMenuItem(
                      value: state,
                      child: Text(state, style: const TextStyle(fontSize: 14), overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => selectedState = value),
                ),
                const SizedBox(height: 16),

                // City
                const Text('City *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: cityController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText: 'Enter city',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  onChanged: (value) {
                    if (value.trim().length >= 3 && selectedState != null) {
                      searchPincodesByCityState(setState);
                    }
                  },
                ),

                // PIN options if multiple
                if (showPincodeOptions && availablePincodes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Select your area:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: availablePincodes.map((area) {
                            return InkWell(
                              onTap: () => setState(() {
                                pincodeController.text = area.pincode;
                                showPincodeOptions = false;
                              }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: pincodeController.text == area.pincode ? const Color(0xFF2563EB) : Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: Text(
                                  area.displayText,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: pincodeController.text == area.pincode ? Colors.white : Colors.black87,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                // Address
                const Text('Address (Optional)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: addressController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Enter your full address',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (pincodeController.text.trim().length != 6) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Valid PIN code is required')),
                  );
                  return;
                }
                if (selectedState == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('State is required')),
                  );
                  return;
                }
                if (cityController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('City is required')),
                  );
                  return;
                }
                Navigator.pop(context, true);
              },
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    // Get values before disposing
    final pincodeValue = pincodeController.text.trim();
    final cityValue = cityController.text.trim();
    final addressValue = addressController.text.trim();

    // Dispose controllers
    await Future.delayed(const Duration(milliseconds: 100));
    pincodeController.dispose();
    cityController.dispose();
    addressController.dispose();

    if (result == true && mounted) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.phoneNumber)
            .update({
          'pincode': pincodeValue,
          'state': selectedState,
          'city': cityValue,
          'address': addressValue.isEmpty ? null : addressValue,
        });

        // Force refresh from Firestore to get updated values (no automatic snackbar)
        await _refreshUserData(showSnackbar: false);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location updated successfully!')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error updating location: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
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
            'Profile',
            style: TextStyle(color: Colors.black),
          ),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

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
          'Profile',
          style: TextStyle(color: Colors.black),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
          children: [
            // Profile Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // Profile Picture / Initials with Edit Button
                  Stack(
                    children: [
                      // Profile Picture
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB),
                          shape: BoxShape.circle,
                          image: _userModel?.profilePictureUrl != null
                              ? DecorationImage(
                                  image: CachedNetworkImageProvider(
                                    _userModel!.profilePictureUrl!,
                                  ),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: _userModel?.profilePictureUrl == null
                            ? Center(
                                child: Text(
                                  _getInitials(_userModel?.legalName),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              )
                            : null,
                      ),
                      // Edit Button
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: InkWell(
                          onTap: _uploadProfilePicture,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.grey.shade300,
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              LucideIcons.camera,
                              size: 14,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Name
                  Text(
                    _userModel?.legalName ?? 'User',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),

                  // Profession
                  if (_userModel?.profession != null)
                    Text(
                      _userModel!.profession!,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  const SizedBox(height: 12),

                  // Phone Number with Show/Hide
                  InkWell(
                    onTap: _togglePhoneVisibility,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.phone,
                            size: 16,
                            color: Colors.grey.shade700,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _phoneVisible
                                ? '+91 ${widget.phoneNumber}'
                                : _maskPhoneNumber(widget.phoneNumber),
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            _phoneVisible ? LucideIcons.eyeOff : LucideIcons.eye,
                            size: 16,
                            color: Colors.grey.shade700,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            // Account Information Section
            _buildSectionHeader('Account Information'),
            _buildListTile(
              icon: LucideIcons.user,
              title: 'Legal Name',
              subtitle: _userModel?.legalName ?? 'Not set',
              trailing: _userModel?.isNameLocked == true
                  ? const Icon(LucideIcons.lock, size: 16, color: Colors.grey)
                  : null,
            ),
            _buildListTile(
              icon: LucideIcons.briefcase,
              title: 'Profession',
              subtitle: _userModel?.profession ?? 'Not set',
            ),
            
            // Expandable Agreements Section
            InkWell(
              onTap: () {
                setState(() {
                  _agreementsExpanded = !_agreementsExpanded;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            LucideIcons.fileText,
                            size: 20,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total Agreements',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$_agreementCount',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          _agreementsExpanded 
                              ? LucideIcons.chevronUp 
                              : LucideIcons.chevronDown,
                          size: 20,
                          color: Colors.grey[600],
                        ),
                      ],
                    ),
                    
                    // Expanded Details
                    if (_agreementsExpanded) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: [
                            _buildStatusRow('Pending', _agreementsByStatus['pending'] ?? 0, Colors.orange),
                            const SizedBox(height: 8),
                            _buildStatusRow('Active', _agreementsByStatus['active'] ?? 0, Colors.blue),
                            const SizedBox(height: 8),
                            _buildStatusRow('Completed', _agreementsByStatus['completed'] ?? 0, Colors.green),
                            const SizedBox(height: 8),
                            _buildStatusRow('Rejected', _agreementsByStatus['rejected'] ?? 0, Colors.red),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const Divider(height: 1),

            // My Reported Issues
            _buildListTile(
              icon: LucideIcons.flag,
              title: 'My Reported Issues',
              subtitle: 'View all your reported disputes',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => MyReportedIssuesScreen(
                      phoneNumber: widget.phoneNumber,
                    ),
                  ),
                );
              },
              trailing: const Icon(LucideIcons.chevronRight, size: 16),
            ),
            
            _buildListTile(
              icon: LucideIcons.shield,
              title: 'Blocked Numbers',
              subtitle: 'Manage blocked contacts',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => BlockedNumbersScreen(
                      userPhone: widget.phoneNumber,
                    ),
                  ),
                );
              },
              trailing: const Icon(LucideIcons.chevronRight, size: 16),
            ),

            const Divider(height: 1),

            // Location Section
            _buildSectionHeader('Location'),
            _buildListTile(
              icon: LucideIcons.mapPin,
              title: 'Location',
              subtitle: _buildLocationString(),
              onTap: () => _editLocation(),
              trailing: const Icon(LucideIcons.edit2, size: 16),
            ),
            _buildListTile(
              icon: LucideIcons.home,
              title: 'Address',
              subtitle: _userModel?.address != null && _userModel!.address!.isNotEmpty
                  ? _userModel!.address!
                  : 'Not set',
              onTap: () => _editLocation(),
              trailing: const Icon(LucideIcons.edit2, size: 16),
            ),

            const Divider(height: 1),

            // Security Section
            _buildSectionHeader('Security'),
            _buildListTile(
              icon: LucideIcons.lock,
              title: 'Change PIN',
              subtitle: 'Update your 6-digit PIN',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChangePinScreen(phoneNumber: widget.phoneNumber),
                  ),
                );
              },
              trailing: const Icon(LucideIcons.chevronRight, size: 20),
            ),
            _buildListTile(
              icon: LucideIcons.smartphone,
              title: 'Device',
              subtitle: _userModel?.deviceModel ?? 'Unknown',
            ),

            const Divider(height: 1),

            // About Section
            _buildSectionHeader('About'),
            _buildListTile(
              icon: LucideIcons.info,
              title: 'App Version',
              subtitle: '1.0.0 (MVP)',
            ),
            _buildListTile(
              icon: LucideIcons.fileText,
              title: 'Terms & Privacy',
              subtitle: 'View legal information',
              onTap: () {
                // TODO: Implement terms
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Terms & Privacy coming soon'),
                  ),
                );
              },
              trailing: const Icon(LucideIcons.chevronRight, size: 20),
            ),

            const SizedBox(height: 24),

            // Logout Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(LucideIcons.logOut),
                  label: const Text('Logout'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Account Created Info
            if (_userModel?.createdAt != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Account created on ${_formatDate(_userModel!.createdAt)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

            const SizedBox(height: 32),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade700,
        ),
      ),
    );
  }

  Widget _buildListTile({
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 20, color: Colors.grey.shade700),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 13,
          color: Colors.grey.shade600,
        ),
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Widget _buildStatusRow(String label, int count, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.black87,
            ),
          ),
        ),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

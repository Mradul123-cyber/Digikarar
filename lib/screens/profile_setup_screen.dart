import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../widgets/location_permission_dialog.dart';
import '../widgets/searchable_dropdown.dart';
import '../services/auth_service.dart';
import '../services/pincode_service.dart';
import '../services/user_cache_service.dart';
import 'phone_entry_screen.dart';

class ProfileSetupScreen extends StatefulWidget {
  final String phoneNumber;
  final VoidCallback onComplete;

  const ProfileSetupScreen({
    super.key,
    required this.phoneNumber,
    required this.onComplete,
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _cityController = TextEditingController();
  final _addressController = TextEditingController();
  final _professionController = TextEditingController();
  
  bool _agreedToTerms = false;
  bool _isLoading = false;
  bool _isLookingUpPincode = false;
  String _errorMessage = '';
  
  // Location data
  String? _selectedState;
  List<PostalArea> _availablePincodes = [];
  bool _showPincodeOptions = false;

  @override
  void dispose() {
    _nameController.dispose();
    _pincodeController.dispose();
    _cityController.dispose();
    _addressController.dispose();
    _professionController.dispose();
    super.dispose();
  }

  Future<void> _lookupPincode(String pincode) async {
    if (pincode.length != 6) return;
    
    setState(() {
      _isLookingUpPincode = true;
    });

    try {
      final postalInfo = await PincodeService.lookupByPincode(pincode);
      
      if (postalInfo != null && mounted) {
        setState(() {
          _cityController.text = postalInfo.city;
          _selectedState = postalInfo.state;
          _isLookingUpPincode = false;
          _errorMessage = '';
          _availablePincodes = [];
          _showPincodeOptions = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ ${postalInfo.city}, ${postalInfo.state}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      } else if (mounted) {
        setState(() {
          _isLookingUpPincode = false;
          _errorMessage = 'Invalid PIN code. Please check and try again.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLookingUpPincode = false;
          _errorMessage = 'Could not verify PIN code. Check your internet connection.';
        });
      }
    }
  }

  Future<void> _searchPincodesByCityState() async {
    if (_cityController.text.trim().isEmpty || _selectedState == null) {
      return;
    }

    setState(() {
      _isLookingUpPincode = true;
      _showPincodeOptions = false;
    });

    try {
      final pincodes = await PincodeService.searchByCity(_cityController.text.trim());
      
      if (mounted) {
        // Filter by selected state
        final statePincodes = pincodes.where((p) => p.state == _selectedState).toList();
        
        setState(() {
          _availablePincodes = statePincodes;
          _isLookingUpPincode = false;
          
          if (statePincodes.isEmpty) {
            _errorMessage = 'No PIN codes found for ${_cityController.text.trim()}, $_selectedState';
          } else if (statePincodes.length == 1) {
            // Auto-fill if only one PIN code exists
            _pincodeController.text = statePincodes.first.pincode;
            _showPincodeOptions = false;
          } else {
            // Show options if multiple PIN codes
            _showPincodeOptions = true;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLookingUpPincode = false;
          _errorMessage = 'Could not fetch PIN codes. Check your internet connection.';
        });
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (_pincodeController.text.length != 6) {
      setState(() {
        _errorMessage = 'Please enter a valid 6-digit PIN code';
      });
      return;
    }
    
    if (_selectedState == null) {
      setState(() {
        _errorMessage = 'Please select a state';
      });
      return;
    }
    
    if (!_agreedToTerms) {
      setState(() {
        _errorMessage = 'Please accept the legal declaration';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
          .update({
        'legalName': _nameController.text.trim(),
        'pincode': _pincodeController.text.trim(),
        'city': _cityController.text.trim(),
        'state': _selectedState,
        'address': _addressController.text.trim().isEmpty 
            ? null 
            : _addressController.text.trim(),
        'profession': _professionController.text.trim(),
        'profileCompleted': true,
      });

      // Refresh user cache with new profile data
      await UserCacheService.refreshUser(widget.phoneNumber);

      if (mounted) {
        widget.onComplete();
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to save profile. Please try again.';
      });
      print('Error saving profile: $e');
    }
  }

  Future<void> _discardNumber() async {
    final shouldDiscard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(LucideIcons.alertTriangle, color: Colors.orange, size: 24),
            SizedBox(width: 12),
            Text('Discard Number?', style: TextStyle(fontSize: 18)),
          ],
        ),
        content: const Text(
          'This will delete your account data and you\'ll need to re-enter your phone number and PIN.',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Discard'),
          ),
        ],
      ),
    );

    if (shouldDiscard != true) return;

    setState(() => _isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
          .delete();

      await AuthService.logout();

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (context) => const PhoneEntryScreen(),
          ),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to discard number. Please try again.';
        });
      }
      print('Error discarding number: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Dismiss keyboard and unfocus when tapping anywhere
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Close button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        onPressed: _isLoading ? null : _discardNumber,
                        icon: const Icon(LucideIcons.x),
                        tooltip: 'Discard and use different number',
                        color: Colors.grey[600],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Icon
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.userCheck,
                        size: 48,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Title
                  const Text(
                    'Complete Your Profile',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),

                  const Text(
                    'This information will appear on legal agreements',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),

                  // Legal Warning
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(LucideIcons.alertTriangle, color: Colors.amber.shade700, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'IMPORTANT NOTICE',
                              style: TextStyle(
                                color: Colors.amber.shade900,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '• Your name will appear on all legal agreements\n'
                          '• Must match your government-issued ID\n'
                          '• Cannot be changed once set (permanent)\n'
                          '• False information may lead to legal action',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.amber.shade900,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Legal Name
                  const Text('Full Legal Name *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      hintText: 'As per Aadhaar/PAN Card',
                      prefixIcon: const Icon(LucideIcons.user),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) return 'Legal name is required';
                      if (value.trim().length < 3) return 'Name must be at least 3 characters';
                      if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value.trim())) {
                        return 'Please enter a valid name (letters only)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  // PIN Code (Option 1: Enter PIN directly)
                  const Text('PIN Code *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _pincodeController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    decoration: InputDecoration(
                      hintText: 'Enter 6-digit PIN code',
                      prefixIcon: const Icon(LucideIcons.mapPin),
                      suffixIcon: _isLookingUpPincode
                          ? const Padding(
                              padding: EdgeInsets.all(12.0),
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF2563EB)),
                              ),
                            )
                          : _pincodeController.text.length == 6
                              ? const Icon(LucideIcons.checkCircle, color: Colors.green)
                              : null,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                    ),
                    onChanged: (value) {
                      if (value.length == 6) {
                        _lookupPincode(value);
                      }
                    },
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) return 'PIN code is required';
                      if (value.length != 6) return 'PIN code must be 6 digits';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  
                  Text(
                    '💡 Enter PIN to auto-fill City & State, OR select them below',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 20),

                  // State Dropdown with Search
                  const Text('State *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  SearchableDropdown(
                    value: _selectedState,
                    items: PincodeService.getIndianStates(),
                    hintText: 'Select your state',
                    labelText: 'Select State',
                    prefixIcon: LucideIcons.map,
                    onChanged: (value) {
                      setState(() {
                        _selectedState = value;
                      });
                    },
                    validator: (value) => value == null || value.isEmpty ? 'Please select a state' : null,
                  ),
                  const SizedBox(height: 20),

                  // City (Simple text input)
                  const Text('City/District *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _cityController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      hintText: _selectedState == null ? 'Select state first' : 'Enter your city',
                      prefixIcon: const Icon(LucideIcons.building2),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                    ),
                    onChanged: (value) {
                      // Auto-search PIN codes when city changes (debounced by length check)
                      if (value.trim().length >= 3 && _selectedState != null) {
                        _searchPincodesByCityState();
                      }
                    },
                    validator: (value) {
                      if (_selectedState != null && (value == null || value.trim().isEmpty)) {
                        return 'Please enter your city';
                      }
                      if (value != null && value.trim().length < 2) {
                        return 'City name must be at least 2 characters';
                      }
                      return null;
                    },
                  ),
                  
                  // Show PIN code options if multiple found
                  if (_showPincodeOptions && _availablePincodes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(LucideIcons.info, size: 16, color: Colors.blue.shade700),
                              const SizedBox(width: 8),
                              Text(
                                'Select your area PIN code:',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blue.shade900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _availablePincodes.map((area) {
                              final isSelected = _pincodeController.text == area.pincode;
                              return InkWell(
                                onTap: () {
                                  setState(() {
                                    _pincodeController.text = area.pincode;
                                    _showPincodeOptions = false;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isSelected ? const Color(0xFF2563EB) : Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isSelected ? const Color(0xFF2563EB) : Colors.grey.shade300,
                                    ),
                                  ),
                                  child: Text(
                                    area.displayText,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isSelected ? Colors.white : Colors.black87,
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
                  const SizedBox(height: 20),

                  // Address (Optional)
                  const Text('Address (Optional)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _addressController,
                    textCapitalization: TextCapitalization.words,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: 'Your full address',
                      prefixIcon: const Icon(LucideIcons.home),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Profession
                  const Text('Profession *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _professionController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      hintText: 'e.g. Plumber, Electrician, Carpenter',
                      prefixIcon: const Icon(LucideIcons.briefcase),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) return 'Profession is required';
                      if (value.trim().length < 3) return 'Profession must be at least 3 characters';
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // Agreement Checkbox
                  InkWell(
                    onTap: () {
                      setState(() {
                        _agreedToTerms = !_agreedToTerms;
                        _errorMessage = '';
                      });
                    },
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: _agreedToTerms,
                          onChanged: (value) {
                            setState(() {
                              _agreedToTerms = value ?? false;
                              _errorMessage = '';
                            });
                          },
                          activeColor: const Color(0xFF2563EB),
                        ),
                        const Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(top: 12),
                            child: Text(
                              'I certify that this is my real legal name and location information, and understand the legal consequences of providing false information',
                              style: TextStyle(fontSize: 13, height: 1.4),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Error Message
                  if (_errorMessage.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _errorMessage,
                        style: const TextStyle(color: Colors.red, fontSize: 14),
                        textAlign: TextAlign.center,
                      ),
                    ),

                  const SizedBox(height: 24),

                  // Continue Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        disabledBackgroundColor: Colors.grey.shade300,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                              'Continue',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  Text(
                    'You can set a profile picture later from your profile settings',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

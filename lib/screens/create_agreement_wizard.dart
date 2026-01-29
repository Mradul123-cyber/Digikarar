import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:open_filex/open_filex.dart';
import 'dart:math';
import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../models/agreement_wizard_data.dart';
import '../services/notification_service.dart';
import '../widgets/wizard/step_indicator.dart';
import '../widgets/wizard/step_0_user_details.dart';
import '../widgets/wizard/step_1_client_details.dart';
import '../widgets/wizard/step_2_job_details.dart';
import '../widgets/wizard/step_3_scope_of_work.dart';
import '../widgets/wizard/step_4_payment_details.dart';
import '../widgets/wizard/step_5_photos.dart';
import '../widgets/wizard/step_6_review.dart';
import '../utils/agreement_pdf_generator.dart';
import '../utils/device_metadata.dart';
import '../utils/section_65b_certificate.dart';
import 'mpin_verification_screen.dart';
import 'home_screen.dart';


class CreateAgreementWizard extends StatefulWidget {
  final String phoneNumber; // User's phone number
  final AgreementRole userRole; // User's role in this agreement

  const CreateAgreementWizard({
    super.key,
    required this.phoneNumber,
    required this.userRole,
  });

  @override
  State<CreateAgreementWizard> createState() => _CreateAgreementWizardState();
}

class _CreateAgreementWizardState extends State<CreateAgreementWizard> {
  final PageController _pageController = PageController();
  final AgreementWizardData _wizardData = AgreementWizardData();
  final ImagePicker _picker = ImagePicker();

  // Controllers
  final _clientNameController = TextEditingController();
  final _clientPhoneController = TextEditingController();
  final _jobDescriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final _advanceAmountController = TextEditingController();

  int _currentStep = 0;
  bool _isLoading = false;
  bool _isProcessing = false; // Prevents multi-click bypass
  bool _returnToReview = false;
  String _userLegalName = ''; // User's legal name from profile
  bool _profileLoaded = false; // Track if profile has loaded

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
          .get();
      
      if (userDoc.exists && mounted) {
        final userData = userDoc.data();
        setState(() {
          _userLegalName = userData?['legalName'] ?? 'User';
          
          // Auto-fill location from profile (pincode, state, city, address)
          // User can still edit these in Step 0 if needed
          if (userData?['pincode'] != null && userData!['pincode'].toString().isNotEmpty) {
            _wizardData.userPincode = userData['pincode'];
          }
          if (userData?['state'] != null && userData!['state'].toString().isNotEmpty) {
            _wizardData.userState = userData['state'];
          }
          if (userData?['city'] != null && userData!['city'].toString().isNotEmpty) {
            _wizardData.userCity = userData['city'];
          }
          if (userData?['address'] != null && userData!['address'].toString().isNotEmpty) {
            _wizardData.userAddress = userData['address'];
          }
          
          _profileLoaded = true; // Mark profile as loaded
        });
      }
    } catch (e) {
      // Handle error silently, keep default name
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _clientNameController.dispose();
    _clientPhoneController.dispose();
    _jobDescriptionController.dispose();
    _amountController.dispose();
    _advanceAmountController.dispose();
    super.dispose();
  }

  String _generateCode() {
    final random = Random();
    return (1000 + random.nextInt(9000)).toString();
  }

  /// Generates SHA-256 cryptographic hash for agreement integrity
  /// Used for tamper detection and legal proof (Section 65B requirement)
  String _generateHash(String content) {
    // Convert string to bytes
    final bytes = utf8.encode(content);
    
    // Generate SHA-256 hash (cryptographically secure)
    final digest = sha256.convert(bytes);
    
    // Return as hexadecimal string
    return digest.toString();
  }

  bool _isCurrentStepValid() {
    switch (_currentStep) {
      case 0:
        return _wizardData.isStep0Valid();
      case 1:
        return _wizardData.isStep1Valid();
      case 2:
        return _wizardData.isStep2Valid();
      case 3:
        return _wizardData.isStep3Valid();
      case 4:
        return _wizardData.isStep4Valid();
      case 5:
        return _wizardData.isStep5Valid();
      case 6:
        return true; // Review screen always valid
      default:
        return false;
    }
  }

  void _handleContinue() async {
    // Dismiss keyboard when continuing
    FocusScope.of(context).unfocus();

    // Prevent multi-click bypass - CRITICAL FIX
    if (_isProcessing) {
      print('⏭️ Ignoring click - already processing');
      return;
    }

    if (!_isCurrentStepValid()) return;
    if (_isLoading) return; // Prevent multiple clicks during save

    // Set processing flag IMMEDIATELY
    setState(() => _isProcessing = true);

    try {
      // Block check for Step 1 (after entering other party details)
      if (_currentStep == 1) {
        final blockStatus = await _checkBlockStatus();
        if (blockStatus != null) {
          // Blocked! Show dialog
          setState(() => _isProcessing = false);
          return; // Don't proceed
        }
      }

      _wizardData.markStepComplete(_currentStep);

      if (_currentStep == 6) {
        // Final step - show confirmation before creating agreement
        setState(() => _isProcessing = false);
        _showCreateConfirmation();
      } else if (_returnToReview && _currentStep < 6) {
        // Return to review after editing
        _pageController.jumpToPage(6);
        setState(() {
          _returnToReview = false;
          _isProcessing = false;
        });
      } else {
        // Next step - animate
        await _pageController.animateToPage(
          _currentStep + 1,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
        
        // Reset processing flag after animation completes
        if (mounted) {
          setState(() => _isProcessing = false);
        }
      }
    } catch (e) {
      print('❌ Error in handleContinue: $e');
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _showCreateConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(LucideIcons.alertCircle, color: Color(0xFF2563EB), size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Create Agreement?',
                style: TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: const SingleChildScrollView(
        child: Text(
          'Are you sure all details are correct? Once created, the agreement PDF will be shared with the other party.\n\nYou will need to verify with your PIN to sign this agreement.',
          style: TextStyle(fontSize: 15),
        ),
      ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(context);
              
              // Verify PIN before creating agreement
              final verified = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (context) => MpinVerificationScreen(
                    phoneNumber: widget.phoneNumber,
                    title: 'Sign Agreement',
                    subtitle: 'Enter your PIN to sign this agreement',
                  ),
                ),
              );
              
              if (verified == true) {
                _createAgreement();
              } else {
                // PIN verification failed or cancelled
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Agreement creation cancelled'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                }
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
            ),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  Future<String?> _checkBlockStatus() async {
    try {
      final otherPartyPhone = _wizardData.clientPhone;
      
      // Normalize phone for comparison
      String normalizePhone(String phone) {
        String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
        if (digits.startsWith('91') && digits.length > 10) {
          digits = digits.substring(2);
        }
        return digits;
      }

      final userPhoneNormalized = normalizePhone(widget.phoneNumber);
      final otherPhoneNormalized = normalizePhone(otherPartyPhone);

      // Get user's blocked list
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
          .get();

      final blockedUsers = userDoc.data()?['blocked_users'] as Map<String, dynamic>? ?? {};

      // Check if WE blocked THEM
      final weBlockedThem = blockedUsers.keys.any((phone) => 
        normalizePhone(phone) == otherPhoneNormalized
      );

      if (weBlockedThem) {
        // Show unblock dialog
        final shouldUnblock = await _showYouBlockedThemDialog(otherPartyPhone);
        if (shouldUnblock == true) {
          // Unblock and continue
          await _unblockNumber(otherPartyPhone);
          return null; // Allow to continue
        }
        return 'blocked_by_you'; // Don't continue
      }

      // Check if THEY blocked US
      final otherUserDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(otherPartyPhone)
          .get();

      final otherBlockedUsers = otherUserDoc.data()?['blocked_users'] as Map<String, dynamic>? ?? {};

      final theyBlockedUs = otherBlockedUsers.keys.any((phone) =>
        normalizePhone(phone) == userPhoneNormalized
      );

      if (theyBlockedUs) {
        // Show error dialog
        await _showTheyBlockedYouDialog();
        return 'blocked_by_them'; // Don't continue
      }

      return null; // No blocks, all good
    } catch (e) {
      print('Error checking block status: $e');
      return null; // On error, allow to continue
    }
  }

  Future<bool?> _showYouBlockedThemDialog(String phone) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(LucideIcons.shield, color: Colors.orange.shade700, size: 24),
            const SizedBox(width: 12),
            const Text('User Blocked'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You have blocked $phone'),
            const SizedBox(height: 12),
            const Text(
              'You cannot create agreements with blocked users.',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 8),
            const Text(
              'Unblock this number to continue?',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Unblock & Continue'),
          ),
        ],
      ),
    );
  }

  Future<void> _showTheyBlockedYouDialog() {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(LucideIcons.shieldAlert, color: Colors.red.shade700, size: 24),
            const SizedBox(width: 12),
            const Text('Cannot Create Agreement'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This user has restricted agreements with you.',
              style: TextStyle(fontSize: 14),
            ),
            SizedBox(height: 8),
            Text(
              'You cannot proceed at this time.',
              style: TextStyle(fontSize: 14),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _unblockNumber(String phone) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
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
          SnackBar(content: Text('Error unblocking: $e')),
        );
      }
    }
  }

  void _handleBack() {
    // Dismiss keyboard when going back
    FocusScope.of(context).unfocus();

    if (_currentStep > 0) {
      _pageController.animateToPage(
        _currentStep - 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _handleStepTap(int stepIndex) {
    // Only allow navigation to completed steps or current step
    if (_wizardData.completedSteps.contains(stepIndex) || stepIndex == _currentStep) {
      _pageController.animateToPage(
        stepIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _handleEdit(int step) {
    setState(() => _returnToReview = true);
    _pageController.jumpToPage(step);
  }

  Future<void> _createAgreement() async {
    setState(() => _isLoading = true);

    try {
      // 1. Fetch User Data
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.phoneNumber)
          .get();

      final userData = userDoc.data();
      final userLegalName = userData?['legalName'] ?? 'Unknown User';
      final String userPhone = widget.phoneNumber;
      
      // Format user phone with +91 prefix for consistency
      final String formattedUserPhone = '+91$userPhone';

      // 2. Determine Worker and Client details based on Role
      String? workerName, clientName; // Nullable - can be null if not provided
      String workerPhone, workerId;
      String clientPhone;
      Map<String, dynamic> workerData, clientData;
      
      // Address assignment:
      // - User's address comes from Step 0 (userCity, userAddress)
      // - Other party's address comes from Step 1 (clientCity, clientAddress)
      String? workerCity, workerAddress;
      String? clientCity, clientAddress;

      if (widget.userRole == AgreementRole.serviceProvider) {
        // User is the Service Provider (Worker)
        workerName = userLegalName;
        workerPhone = formattedUserPhone; // Use formatted phone
        workerId = widget.phoneNumber;
        
        // Worker's address from Step 0 (user's details)
        workerCity = _wizardData.userCity.isNotEmpty ? _wizardData.userCity : null;
        workerAddress = _wizardData.userAddress.isNotEmpty ? _wizardData.userAddress : null;
        
        // Other party is Client - their details from Step 1 (optional)
        // If empty, will be fetched from profile when they accept
        clientName = _wizardData.clientName.trim().isNotEmpty ? _wizardData.clientName.trim() : null;
        clientPhone = _wizardData.fullPhoneNumber;
        clientCity = _wizardData.clientCity.trim().isNotEmpty ? _wizardData.clientCity.trim() : null;
        clientAddress = _wizardData.clientAddress.trim().isNotEmpty ? _wizardData.clientAddress.trim() : null;

        workerData = {
          'id': workerId,
          'name': workerName,
          'phone': workerPhone,
          'profession': userData?['profession'] ?? 'Service Provider',
          'pincode': _wizardData.userPincode, // From user's profile (Step 0)
          'state': _wizardData.userState, // From user's profile (Step 0)
          'city': workerCity,
          'address': workerAddress,
          'profileDataComplete': true, // Creator's data is always complete
        };

        clientData = {
          'name': clientName, // null if not provided - will auto-fill
          'phone': clientPhone,
          'pincode': _wizardData.clientPincode, // Will be null, fetched on accept
          'state': _wizardData.clientState, // Will be null, fetched on accept
          'city': clientCity, // null if not provided - will auto-fill
          'address': clientAddress,
          'needsProfileFetch': clientName == null || clientCity == null, // Flag for auto-fetch
        };
      } else {
        // User is the Client
        clientName = userLegalName;
        clientPhone = formattedUserPhone; // Use formatted phone
        
        // Client's address from Step 0 (user's details)
        clientCity = _wizardData.userCity.isNotEmpty ? _wizardData.userCity : null;
        clientAddress = _wizardData.userAddress.isNotEmpty ? _wizardData.userAddress : null;
        
        // Other party is Service Provider - their details from Step 1 (optional)
        // If empty, will be fetched from profile when they accept
        workerName = _wizardData.clientName.trim().isNotEmpty ? _wizardData.clientName.trim() : null;
        workerPhone = _wizardData.fullPhoneNumber;
        workerId = 'pending_${GlobalKey().toString()}'; // Placeholder ID for unregistered worker
        workerCity = _wizardData.clientCity.trim().isNotEmpty ? _wizardData.clientCity.trim() : null;
        workerAddress = _wizardData.clientAddress.trim().isNotEmpty ? _wizardData.clientAddress.trim() : null;

        clientData = {
          'name': clientName,
          'phone': clientPhone,
          'pincode': _wizardData.userPincode, // From user's profile (Step 0)
          'state': _wizardData.userState, // From user's profile (Step 0)
          'city': clientCity,
          'address': clientAddress,
          'profileDataComplete': true, // Creator's data is always complete
        };

        workerData = {
          'id': workerId,
          'name': workerName, // null if not provided - will auto-fill
          'phone': workerPhone,
          'profession': 'Service Provider',
          'pincode': _wizardData.clientPincode, // Will be null, fetched on accept
          'state': _wizardData.clientState, // Will be null, fetched on accept
          'city': workerCity, // null if not provided - will auto-fill
          'address': workerAddress,
          'needsProfileFetch': workerName == null || workerCity == null, // Flag for auto-fetch
        };
      }


      // Capture device metadata
      final deviceMetadata = await DeviceMetadata.capture();

      final code = _generateCode();
      final agreementId = 'DH-$code';

      final agreementContent = '''
Worker: $workerName
Client: $clientName
Phone (Worker): $workerPhone
Phone (Client): $clientPhone
Job: ${_wizardData.jobDescription}
Amount: ₹${_wizardData.totalAmount}
Date: ${_wizardData.completionDate?.toIso8601String() ?? 'reasonable_time'}
Scope: ${_wizardData.getScopeList().join(', ')}
''';

      final agreementHash = _generateHash(agreementContent);

      // Generate Section 65B certificate
      // The 'creator' metadata is what we capture now.
      // If creator is Worker, it goes to workerConsent. If Client, clientConsent.
      
      DeviceMetadata? workerMetaForCert = widget.userRole == AgreementRole.serviceProvider ? deviceMetadata : null;
      DeviceMetadata? clientMetaForCert = widget.userRole == AgreementRole.client ? deviceMetadata : null;

      final certificate65B = Section65BCertificate.generate(
        agreementId: agreementId,
        agreementHash: agreementHash,
        workerMetadata: workerMetaForCert, 
        clientMetadata: clientMetaForCert,
        creatorRole: widget.userRole == AgreementRole.client ? 'client' : 'worker',
      );

      final agreementData = {
        'agreementId': agreementId,
        'code': code,
        'agreementTitle': _wizardData.agreementTitle.trim().isEmpty
            ? null
            : _wizardData.agreementTitle.trim(),
        'status': 'pending',
        'createdByRole': widget.userRole.name, // Track who created it
        'worker': workerData,
        'client': clientData,
        'jobDescription': _wizardData.jobDescription,
        'amount': _wizardData.totalAmount,
        'paymentMode': 'cash',
        'paymentTerms': _wizardData.paymentType,
        'advanceAmount': _wizardData.paymentType == 'advance'
            ? _wizardData.advanceAmount
            : 0,
        'paymentMilestones': _wizardData.paymentType == 'custom'
            ? _wizardData.paymentMilestones.map((m) => m.toMap()).toList()
            : [],
        'completionDate': _wizardData.completionDate != null 
            ? Timestamp.fromDate(_wizardData.completionDate!)
            : null, // Null for "reasonable time" option
        'scope': _wizardData.getScopeList(),
        'createdAt': FieldValue.serverTimestamp(),
        'confirmedAt': null,
        'completedAt': null,
        'beforePhotos': [],
        'afterPhotos': [],
        'legalProof': {
          'agreementHash': agreementHash,
          'workerConsent': widget.userRole == AgreementRole.serviceProvider ? {
            'timestamp': deviceMetadata.timestamp.toIso8601String(),
            'deviceId': deviceMetadata.deviceId,
            'deviceModel': deviceMetadata.deviceModel,
            'osVersion': deviceMetadata.osVersion,
            'appVersion': deviceMetadata.appVersion,
            'latitude': deviceMetadata.latitude,
            'longitude': deviceMetadata.longitude,
            'gpsLocation': deviceMetadata.getLocationString(),
            'authMethod': 'PIN', 
            'action': 'created_agreement',
          } : null,
          'clientConsent': widget.userRole == AgreementRole.client ? {
            'timestamp': deviceMetadata.timestamp.toIso8601String(),
            'deviceId': deviceMetadata.deviceId,
            'deviceModel': deviceMetadata.deviceModel,
            'osVersion': deviceMetadata.osVersion,
            'appVersion': deviceMetadata.appVersion,
            'latitude': deviceMetadata.latitude,
            'longitude': deviceMetadata.longitude,
            'gpsLocation': deviceMetadata.getLocationString(),
            'authMethod': 'PIN', 
            'action': 'created_agreement',
          } : null,
          'systemInfo': {
            'appVersion': '1.0.0',
            'createdBy': 'DigiKarar App',
            'certificateFormat': 'BSA_2023_Section_63',
          },
          'section65BCertificate': certificate65B,
        },
        'certificateUrl': null,
        'creatorPhone': formattedUserPhone, // Track who created this agreement
        'creatorRole': widget.userRole == AgreementRole.client ? 'client' : 'worker',
        'completion': {
          'client': {
            'markedComplete': false,
            'markedAt': null,
            'rating': null,
            'review': null,
          },
          'worker': {
            'confirmedPayment': false,
            'confirmedAt': null,
            'paymentMethod': null,
          },
        },
      };

      // Save to Firestore
      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(agreementId)
          .set(agreementData)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw Exception('Request timed out. Please check your internet connection.');
            },
          );

      // Lock the user's legal name after first agreement (if not already locked)
      try {
        final userDocRef = FirebaseFirestore.instance
            .collection('users')
            .doc(widget.phoneNumber);
        
        final userDoc = await userDocRef.get();
        if (userDoc.exists && userDoc.data()?['nameLockedAt'] == null) {
          await userDocRef.update({
            'nameLockedAt': FieldValue.serverTimestamp(),
          });
        }
      } catch (e) {
        // Non-critical, continue even if this fails
        print('Note: Could not lock user name: $e');
      }

      // Notification will be sent automatically by Cloud Function 'onAgreementCreated'
      // No need to send it here to avoid duplicates

      // Generate PDF with complete address information
      // Use placeholders for null values (will be filled when other party accepts)
      final pdfPath = await AgreementPdfGenerator.generateAgreementPdf(
        agreementId: agreementId,
        agreementTitle: _wizardData.agreementTitle.trim().isEmpty 
            ? null 
            : _wizardData.agreementTitle.trim(),
        workerName: workerName ?? '[To be confirmed]', // Placeholder if null
        workerPhone: workerPhone,
        workerPincode: widget.userRole == AgreementRole.serviceProvider 
            ? _wizardData.userPincode 
            : _wizardData.clientPincode,
        workerState: widget.userRole == AgreementRole.serviceProvider 
            ? _wizardData.userState 
            : _wizardData.clientState,
        workerCity: workerCity,         // Can be null
        workerAddress: workerAddress,   // Can be null
        clientName: clientName ?? '[To be confirmed]', // Placeholder if null
        clientPhone: clientPhone,
        clientPincode: widget.userRole == AgreementRole.client 
            ? _wizardData.userPincode 
            : _wizardData.clientPincode,
        clientState: widget.userRole == AgreementRole.client 
            ? _wizardData.userState 
            : _wizardData.clientState,
        clientCity: clientCity,         // Can be null
        clientAddress: clientAddress,   // Can be null
        jobDescription: _wizardData.jobDescription,
        completionDate: _wizardData.completionDate, // Can be null for reasonable time
        scopeOfWork: _wizardData.getScopeList(), // Includes both preset options and custom items
        totalAmount: (_wizardData.totalAmount ?? 0).toDouble(),
        paymentType: _wizardData.paymentType,
        advanceAmount: _wizardData.advanceAmount?.toDouble(),
        paymentMilestones: _wizardData.paymentMilestones.map((m) => {
          'name': m.name,
          'amount': m.amount,
          'expectedDate': m.expectedDate,
          'description': m.description,
        }).toList(),
        createdAt: DateTime.now(),
        workerMetadata: workerMetaForCert, 
        clientMetadata: clientMetaForCert, // Pass client metadata if client is creating
        certificate65B: certificate65B,
        creatorRole: widget.userRole == AgreementRole.client ? 'client' : 'worker',
      );

      // Upload PDF to Firebase Storage for permanent backup
      print('📤 Starting PDF upload...');
      try {
        final file = File(pdfPath);
        print('📁 PDF file exists: ${await file.exists()}');
        print('📁 PDF file size: ${await file.length()} bytes');
        
        final fileName = 'agreements/$agreementId.pdf';
        print('📂 Upload path: $fileName');
        
        final storageRef = FirebaseStorage.instance.ref().child(fileName);
        print('🔗 Storage ref created');
        
        // Upload file
        print('⏳ Uploading...');
        final uploadTask = await storageRef.putFile(file);
        print('✅ Upload complete!');
        
        // Get download URL
        print('🔗 Getting download URL...');
        final downloadUrl = await uploadTask.ref.getDownloadURL();
        print('✅ Download URL: $downloadUrl');
        
        // Save both local path and cloud URL to Firestore
        print('💾 Saving to Firestore...');
        await FirebaseFirestore.instance
            .collection('agreements')
            .doc(agreementId)
            .update({
          'pdfPath': pdfPath,           // Local path for quick access
          'pdfUrl': downloadUrl,         // Cloud URL for permanent access
          'pdfUploadedAt': FieldValue.serverTimestamp(),
        });
        print('✅ Saved to Firestore!');
      } catch (e, stackTrace) {
        print('❌ PDF upload error: $e');
        print('❌ Stack trace: $stackTrace');
        
        // If upload fails, still save local path
        await FirebaseFirestore.instance
            .collection('agreements')
            .doc(agreementId)
            .update({'pdfPath': pdfPath});
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Warning: PDF uploaded locally but cloud backup failed: $e'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }


      setState(() => _isLoading = false);

      if (mounted) {
        // Navigate to Home Screen with success dialog data
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HomeScreen(
              phoneNumber: widget.phoneNumber,
              // Pass dialog data to show on HomeScreen
              showSuccessDialog: true,
              successDialogData: {
                'agreementId': agreementId,
                'code': code,
                'pdfPath': pdfPath,
                'userRole': widget.userRole.toString(),
              },
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);

      if (mounted) {
        // Better error messages
        String errorMessage = 'Failed to create agreement. ';
        if (e.toString().contains('PERMISSION_DENIED')) {
          errorMessage += 'Permission denied. Please contact support.';
        } else if (e.toString().contains('network') ||
                   e.toString().contains('timeout') ||
                   e.toString().contains('internet')) {
          errorMessage += 'Please check your internet connection and try again.';
        } else {
          errorMessage += 'Please try again.';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: _createAgreement,
            ),
          ),
        );
      }
    }
  }

  // Static method to show PDF success dialog on any context (e.g., HomeScreen)
  static void _showPdfSuccessDialogOnHome(
    BuildContext context,
    String agreementId,
    String code,
    String pdfPath,
    String phoneNumber,
    AgreementRole userRole,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          LucideIcons.checkCircle,
          color: Colors.green,
          size: 48,
        ),
        title: const Text(
          'Agreement Created!',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // PDF Generated Info
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F9FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF2563EB).withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.fileText, size: 20, color: Color(0xFF2563EB)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'PDF agreement has been generated',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              
              // Important: Review Instructions
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.info, size: 18, color: Color(0xFFD97706)),
                        const SizedBox(width: 8),
                        const Text(
                          'PDF Shared Successfully',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'The PDF has been shared with the other party. Please review it yourself to verify all details are correct.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF78350F)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              
              // Legal Validity Notice
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFEF4444)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.alertCircle, size: 18, color: Color(0xFFDC2626)),
                        const SizedBox(width: 8),
                        const Text(
                          'Not Legally Valid Yet',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'This agreement is NOT legally binding until the other party:\n• Reviews and accepts the terms\n• Enters their 6-digit MPIN for verification',
                      style: TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              // Open PDF
              await OpenFilex.open(pdfPath);
            },
            icon: const Icon(LucideIcons.eye),
            label: const Text('View PDF'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext); // Close dialog
              // Navigate to CreateAgreementWizard
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CreateAgreementWizard(
                    phoneNumber: phoneNumber,
                    userRole: userRole,
                  ),
                ),
              );
            },
            icon: const Icon(LucideIcons.plus),
            label: const Text('Create Another'),
          ),
        ],
        actionsAlignment: MainAxisAlignment.spaceBetween,
      ),
    );
  }

  // Original instance method (kept for backward compatibility if needed elsewhere)
  void _showPdfSuccessDialog(String agreementId, String code, String pdfPath) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(
          LucideIcons.checkCircle,
          color: Colors.green,
          size: 48,
        ),
        title: const Text(
          'Agreement Created!',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // PDF Generated Info
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F9FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF2563EB).withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.fileText, size: 20, color: Color(0xFF2563EB)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'PDF agreement has been generated',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              
              // Important: Review Instructions
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.info, size: 18, color: Color(0xFFD97706)),
                        const SizedBox(width: 8),
                        const Text(
                          'PDF Shared Successfully',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'The PDF has been shared with the other party. Please review it yourself to verify all details are correct.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF78350F)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              
              // Legal Validity Notice
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFEF4444)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.alertCircle, size: 18, color: Color(0xFFDC2626)),
                        const SizedBox(width: 8),
                        const Text(
                          'Not Legally Valid Yet',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'This agreement is NOT legally binding until the other party:\n• Reviews and accepts the terms\n• Enters their 6-digit MPIN for verification',
                      style: TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              // Open PDF
              await OpenFilex.open(pdfPath);
            },
            icon: const Icon(LucideIcons.eye),
            label: const Text('View PDF'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _resetWizard();
            },
            icon: const Icon(LucideIcons.plus),
            label: const Text('Create Another'),
          ),
        ],
        actionsAlignment: MainAxisAlignment.spaceBetween,
      ),
    );
  }

  void _resetWizard() {
    _clientNameController.clear();
    _clientPhoneController.clear();
    _jobDescriptionController.clear();
    _amountController.clear();
    _advanceAmountController.clear();
    _wizardData.reset();
    _pageController.jumpToPage(0);
    setState(() {
      _currentStep = 0;
      _returnToReview = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Intercept back button to handle wizard steps
    return PopScope(
      canPop: _currentStep == 0,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: const Color(0xFF2563EB),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(LucideIcons.arrowLeft, color: Colors.white),
            onPressed: () {
              if (_currentStep > 0) {
                _handleBack();
              } else {
                Navigator.pop(context);
              }
            },
          ),
          toolbarHeight: 80,
          title: const Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(LucideIcons.fileText, color: Colors.white, size: 24),
                  SizedBox(width: 8),
                  Text(
                    'DigiKarar',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 4),
              Padding(
                padding: EdgeInsets.only(left: 8.0), // Nudged right
                child: Text(
                  'Legally Binding • Instantly Secure',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          centerTitle: true,
          actions: [
            // Invisible text to balance the leading icon for perfect centering
            const Opacity(
              opacity: 0,
              child: IconButton(
                icon: Icon(LucideIcons.arrowLeft), 
                onPressed: null, 
              ),
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  StepIndicator(
                    currentStep: _currentStep + 1,
                    totalSteps: 7,
                    completedSteps: _wizardData.completedSteps,
                    onStepTap: _handleStepTap,
                  ),
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      onPageChanged: (index) => setState(() => _currentStep = index),
                      children: [
                        // Step 0: User Details
                        Step0UserDetails(
                          key: ValueKey('step0_$_profileLoaded'),
                          wizardData: _wizardData,
                          onUpdate: () => setState(() {}),
                          legalName: _userLegalName,
                        ),
                        // Step 1: Other Party Details
                        Step1ClientDetails(
                          wizardData: _wizardData,
                          nameController: _clientNameController,
                          phoneController: _clientPhoneController,
                          onPhoneChanged: (phone) => setState(() {}),
                          onUpdate: () => setState(() {}),
                          userRole: widget.userRole,
                          userPhone: widget.phoneNumber,
                        ),
                        Step2JobDetails(
                          wizardData: _wizardData,
                          descriptionController: _jobDescriptionController,
                          onUpdate: () => setState(() {}),
                        ),
                        Step3ScopeOfWork(
                          wizardData: _wizardData,
                          onUpdate: () => setState(() {}),
                        ),
                        Step4PaymentDetails(
                          wizardData: _wizardData,
                          amountController: _amountController,
                          advanceAmountController: _advanceAmountController,
                          onUpdate: () => setState(() {}),
                        ),
                        Step5Photos(
                          wizardData: _wizardData,
                          picker: _picker,
                        ),
                        Step6Review(
                          wizardData: _wizardData,
                          onEdit: _handleEdit,
                          userRole: widget.userRole,
                          userLegalName: _userLegalName, // Pass user's name
                          userPhone: widget.phoneNumber, // Pass user's phone
                        ),
                      ],
                    ),
                  ),
                  _buildBottomNavigation(),
                ],
              ),
      ),
    );
  }

  Widget _buildBottomNavigation() {
    final isValid = _isCurrentStepValid();
    final buttonText = _currentStep == 6 ? 'Create Agreement' : 'Continue';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            if (_currentStep > 0)
              OutlinedButton(
                onPressed: _handleBack,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF2563EB),
                  side: const BorderSide(color: Color(0xFF2563EB)),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(LucideIcons.chevronLeft, size: 18),
                    SizedBox(width: 4),
                    Text('Back'),
                  ],
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                child: FilledButton(
                  onPressed: isValid ? _handleContinue : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: isValid ? const Color(0xFF2563EB) : const Color(0xFFE5E7EB),
                    foregroundColor: isValid ? Colors.white : const Color(0xFF9CA3AF),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_currentStep == 6)
                        const Icon(Icons.verified, size: 20),
                      if (_currentStep == 6) const SizedBox(width: 8),
                      Text(
                        buttonText,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_currentStep < 6) const SizedBox(width: 8),
                      if (_currentStep < 6)
                        const Icon(LucideIcons.chevronRight, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

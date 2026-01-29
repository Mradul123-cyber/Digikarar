import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'mpin_verification_screen.dart';
import '../services/notification_service.dart';
import '../utils/device_metadata.dart';
import '../utils/agreement_pdf_generator.dart';
import '../utils/section_65b_certificate.dart';

class AgreementDetailsScreen extends StatefulWidget {
  final String agreementId;
  final String userPhone;

  const AgreementDetailsScreen({
    super.key,
    required this.agreementId,
    required this.userPhone,
  });

  @override
  State<AgreementDetailsScreen> createState() => _AgreementDetailsScreenState();
}

class _AgreementDetailsScreenState extends State<AgreementDetailsScreen> {
  bool _isLoading = false;
  bool _hasViewedPdf = false; // Track if user has viewed PDF
  Map<String, dynamic>? _agreementData;
  Map<String, dynamic>? _reportedIssue; // User's reported issue

  @override
  void initState() {
    super.initState();
    _loadAgreement();
    _loadReportedIssue();
  }

  Future<void> _loadAgreement() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .get();

      if (doc.exists && mounted) {
        final data = doc.data()!;
        
        // Check if this user has already viewed the PDF
        final viewedBy = data['pdfViewedBy'] as List<dynamic>?;
        final hasAlreadyViewed = viewedBy?.any((phone) {
          final viewedPhone = normalizePhone(phone.toString());
          final userPhone = normalizePhone(widget.userPhone);
          return viewedPhone == userPhone;
        }) ?? false;
        
        setState(() {
          _agreementData = data;
          _hasViewedPdf = hasAlreadyViewed;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading agreement: $e')),
        );
      }
    }
  }

  Future<void> _loadReportedIssue() async {
    try {
      final issues = await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .collection('issues')
          .where('reportedBy', isEqualTo: widget.userPhone)
          .where('status', whereIn: ['pending', 'investigating'])
          .orderBy('reportedAt', descending: true)
          .limit(1)
          .get();

      if (issues.docs.isNotEmpty && mounted) {
        setState(() {
          _reportedIssue = issues.docs.first.data();
        });
      } else if (mounted) {
        // No active issues, clear the state
        setState(() {
          _reportedIssue = null;
        });
      }
    } catch (e) {
      print('Error loading reported issue: $e');
    }
  }

  String normalizePhone(String phone) {
    String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.startsWith('91') && digits.length > 10) {
      digits = digits.substring(2);
    }
    return digits;
  }

  Future<void> _openPdf() async {
    try {
      String? pdfPath = _agreementData?['pdfPath'] as String?;
      final pdfUrl = _agreementData?['pdfUrl'] as String?;
      final agreementId = _agreementData?['agreementId'] ?? 'agreement';
      final status = _agreementData?['status'] as String?;
      
      print('📖 Opening PDF for: $agreementId (status: $status)');
      print('📁 Local pdfPath: $pdfPath');
      print('☁️ Cloud pdfUrl: ${pdfUrl?.substring(0, 50)}...');
      
      if (pdfPath == null && pdfUrl == null) {
        print('❌ No PDF available - neither path nor URL');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('PDF not available for this agreement'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // For accepted/active agreements, check if we need updated PDF
      final isAccepted = status == 'active' || status == 'completed';
      
      if (isAccepted && pdfUrl != null) {
        final appDir = await getApplicationDocumentsDirectory();
        final cachedPath = '${appDir.path}/$agreementId.pdf';
        final cachedFile = File(cachedPath);
        
        bool needsDownload = true;
        
        // Check if we have a cached version
        if (await cachedFile.exists()) {
          // Check if cached file is newer than acceptance time
          final confirmedAt = _agreementData?['confirmedAt'];
          if (confirmedAt != null) {
            final fileModified = await cachedFile.lastModified();
            final acceptedTime = (confirmedAt as Timestamp).toDate();
            
            // If file was modified AFTER acceptance, it's the updated PDF
            if (fileModified.isAfter(acceptedTime)) {
              print('📂 Using cached updated PDF (modified after acceptance)');
              needsDownload = false;
              
              final result = await OpenFilex.open(cachedPath);
              
              if (result.type == ResultType.done) {
                await _markPdfAsViewed();
                setState(() => _hasViewedPdf = true);
                return;
              }
              // If opening failed, re-download below
              needsDownload = true;
            } else {
              print('⚠️ Cached PDF is older than acceptance - will re-download');
            }
          }
        }
        
        // Download latest PDF from cloud (first time or if cache is outdated)
        if (needsDownload) {
          print('🔄 Downloading latest PDF from cloud');
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Loading latest PDF...'),
                duration: Duration(seconds: 1),
              ),
            );
          }

          print('☁️ Downloading latest PDF to: $cachedPath');
          
          // Download and cache latest version
          final dio = Dio();
          await dio.download(pdfUrl, cachedPath);
          
          print('✅ Downloaded and cached latest PDF');
          
          // Open downloaded file
          final result = await OpenFilex.open(cachedPath);
          
          if (result.type == ResultType.done) {
            await _markPdfAsViewed();
            setState(() => _hasViewedPdf = true);
          } else if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error opening PDF: ${result.message}'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }
      }

      // For pending agreements, try local file first (original behavior)
      if (pdfPath != null) {
        final file = File(pdfPath);
        final exists = await file.exists();
        print('📂 Checking local file: $exists');
        
        if (exists) {
          final result = await OpenFilex.open(pdfPath);
          
          if (result.type == ResultType.done) {
            await _markPdfAsViewed();
            setState(() => _hasViewedPdf = true);
          } else if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error opening PDF: ${result.message}'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }
      }

      // Check if we have a cached copy
      final appDir = await getApplicationDocumentsDirectory();
      final cachedPath = '${appDir.path}/$agreementId.pdf';
      final cachedFile = File(cachedPath);
      
      if (await cachedFile.exists()) {
        print('📂 Using cached PDF from: $cachedPath');
        final result = await OpenFilex.open(cachedPath);
        
        if (result.type == ResultType.done) {
          await _markPdfAsViewed();
          setState(() => _hasViewedPdf = true);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error opening PDF: ${result.message}'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // No local copy, download from cloud
      if (pdfUrl != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Downloading PDF from cloud...'),
              duration: Duration(seconds: 2),
            ),
          );
        }

        print('☁️ Downloading PDF from cloud to: $cachedPath');
        
        final dio = Dio();
        await dio.download(pdfUrl, cachedPath);
        
        print('✅ Downloaded and cached at: $cachedPath');
        
        final result = await OpenFilex.open(cachedPath);
        
        if (result.type == ResultType.done) {
          await _markPdfAsViewed();
          setState(() => _hasViewedPdf = true);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error opening PDF: ${result.message}'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // No PDF available at all
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF not available'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Mark that this user has viewed the PDF
  Future<void> _markPdfAsViewed() async {
    try {
      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .update({
        'pdfViewedBy': FieldValue.arrayUnion([widget.userPhone]),
      });
    } catch (e) {
      print('Error marking PDF as viewed: $e');
    }
  }

  Future<void> _sharePdf() async {
    try {
      String? pdfPath = _agreementData?['pdfPath'] as String?;
      final pdfUrl = _agreementData?['pdfUrl'] as String?;
      final agreementId = _agreementData?['agreementId'] ?? 'Agreement';
      
      print('📤 Share PDF requested');
      print('📁 pdfPath: $pdfPath');
      print('☁️ pdfUrl: $pdfUrl');
      
      if (pdfPath == null && pdfUrl == null) {
        print('❌ No PDF path or URL available');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('PDF not available for this agreement'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      String? filePathToShare;

      // Check if local file exists at original location
      if (pdfPath != null) {
        final file = File(pdfPath);
        if (await file.exists()) {
          filePathToShare = pdfPath;
        }
      }

      // If not at original location, check cache
      if (filePathToShare == null) {
        final appDir = await getApplicationDocumentsDirectory();
        final cachedPath = '${appDir.path}/$agreementId.pdf';
        final cachedFile = File(cachedPath);
        
        if (await cachedFile.exists()) {
          print('📂 Sharing cached PDF from: $cachedPath');
          filePathToShare = cachedPath;
        }
      }

      // If not cached, download from cloud
      if (filePathToShare == null && pdfUrl != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Downloading PDF to share...'),
              duration: Duration(seconds: 2),
            ),
          );
        }

        final appDir = await getApplicationDocumentsDirectory();
        final cachedPath = '${appDir.path}/$agreementId.pdf';
        
        print('☁️ Downloading PDF from cloud to: $cachedPath');
        
        // Download to app documents directory
        final dio = Dio();
        await dio.download(pdfUrl, cachedPath);
        
        print('✅ Downloaded and cached at: $cachedPath');
        filePathToShare = cachedPath;
      }

      // If we still don't have a file, show error
      if (filePathToShare == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('PDF file not found'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Share the PDF file
      await Share.shareXFiles(
        [XFile(filePathToShare)],
        text: 'Agreement $agreementId - DigiKarar',
        subject: 'Legal Agreement - $agreementId',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error sharing PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _acceptAgreement() async {
    // Show PIN verification screen
    final verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => MpinVerificationScreen(
          phoneNumber: widget.userPhone,
          title: 'Verify PIN',
          subtitle: 'Enter your PIN to accept this agreement',
        ),
      ),
    );

    if (verified != true) return;

    // PIN verified, proceed with acceptance
    setState(() => _isLoading = true);
    
    try {
      print('📋 Accepting agreement...');
      
      // 1. Fetch acceptor's profile data
      print('👤 Fetching acceptor profile...');
      final acceptorDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userPhone)
          .get();
      
      if (!acceptorDoc.exists) {
        throw Exception('Your profile not found. Please set up your profile first.');
      }
      
      final acceptorProfile = acceptorDoc.data()!;
      final acceptorName = acceptorProfile['legalName'] as String?;
      final acceptorPincode = acceptorProfile['pincode'] as String?;
      final acceptorState = acceptorProfile['state'] as String?;
      final acceptorCity = acceptorProfile['city'] as String?;
      final acceptorAddress = acceptorProfile['address'] as String?;
      
      if (acceptorName == null || acceptorName.trim().isEmpty) {
        throw Exception('Please set your legal name in your profile first.');
      }
      
      print('✅ Acceptor profile: $acceptorName, Location: $acceptorCity, $acceptorState - $acceptorPincode');
      
      // 2. Capture acceptance device metadata
print('📋 Capturing acceptor device metadata...');
      final acceptorMetadata = await DeviceMetadata.capture();
      
      // 3. Fetch complete agreement data
      print('📥 Fetching agreement data...');
      final agreementDoc = await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .get();
      
      if (!agreementDoc.exists) {
        throw Exception('Agreement not found');
      }
      
      final agreementData = agreementDoc.data()!;
      final creatorRole = agreementData['creatorRole'] as String?;
      
      // Determine who is accepting
      final isAcceptorWorker = creatorRole == 'client';
      final workerData = agreementData['worker'] as Map<String, dynamic>;
      final clientData = agreementData['client'] as Map<String, dynamic>;
      
      // 4. Update acceptor's data with profile info (OVERWRITE creator's entries)
      print('🔄 Updating acceptor data with profile info...');
      Map<String, dynamic> updatedWorkerData = {...workerData};
      Map<String, dynamic> updatedClientData = {...clientData};
      
      if (isAcceptorWorker) {
        // Acceptor is the worker
        updatedWorkerData['name'] = acceptorName; // OVERWRITE
        updatedWorkerData['pincode'] = acceptorPincode; // OVERWRITE
        updatedWorkerData['state'] = acceptorState; // OVERWRITE
        updatedWorkerData['city'] = acceptorCity; // OVERWRITE
        updatedWorkerData['address'] = acceptorAddress; // OVERWRITE
        updatedWorkerData['profileDataComplete'] = true;
        updatedWorkerData['needsProfileFetch'] = false;
        
        print('✅ Updated worker data: ${updatedWorkerData['name']}, ${updatedWorkerData['city']}, ${updatedWorkerData['state']} - ${updatedWorkerData['pincode']}');
      } else {
        // Acceptor is the client
        updatedClientData['name'] = acceptorName; // OVERWRITE
        updatedClientData['pincode'] = acceptorPincode; // OVERWRITE
        updatedClientData['state'] = acceptorState; // OVERWRITE
        updatedClientData['city'] = acceptorCity; // OVERWRITE
        updatedClientData['address'] = acceptorAddress; // OVERWRITE
        updatedClientData['profileDataComplete'] = true;
        updatedClientData['needsProfileFetch'] = false;
        
        print('✅ Updated client data: ${updatedClientData['name']}, ${updatedClientData['city']}, ${updatedClientData['state']} - ${updatedClientData['pincode']}');
      }
      
      // 5. Get existing legal proof
      final legalProof = agreementData['legalProof'] as Map<String, dynamic>?;
      
      // Get creator metadata (already exists)
      final creatorConsentField = isAcceptorWorker ? 'clientConsent' : 'workerConsent';
      final creatorConsentData = legalProof?[creatorConsentField] as Map<String, dynamic>?;
      DeviceMetadata? creatorMetadata;
      if (creatorConsentData != null) {
        creatorMetadata = DeviceMetadata.fromMap(creatorConsentData);
      }
      
      // Create acceptor consent data
      final acceptorConsentData = {
        'timestamp': acceptorMetadata.timestamp.toIso8601String(),
        'deviceId': acceptorMetadata.deviceId,
        'deviceModel': acceptorMetadata.deviceModel,
        'osVersion': acceptorMetadata.osVersion,
        'appVersion': acceptorMetadata.appVersion,
        'latitude': acceptorMetadata.latitude,
        'longitude': acceptorMetadata.longitude,
        'gpsLocation': acceptorMetadata.getLocationString(),
        'authMethod': 'PIN', 
        'action': 'accepted_agreement',
      };
      
      // 6. Generate new Section 65B certificate with both consents
      print('📜 Generating Section 65B certificate...');
      final agreementHash = legalProof?['agreementHash'] ?? '';
      
      final workerMetadata = isAcceptorWorker ? acceptorMetadata : creatorMetadata;
      final clientMetadata = isAcceptorWorker ? creatorMetadata : acceptorMetadata;
      
      final certificate65B = Section65BCertificate.generate(
        agreementId: widget.agreementId,
        agreementHash: agreementHash,
        workerMetadata: workerMetadata, 
        clientMetadata: clientMetadata,
        creatorRole: creatorRole ?? 'worker',
      );
      
      // 7. Regenerate PDF with UPDATED data (profile data, not creator-entered)
      print('📄 Regenerating PDF with updated profile data...');
      final completionDateTimestamp = agreementData['completionDate'] as Timestamp?;
      final completionDate = completionDateTimestamp?.toDate(); // Can be null for reasonable time
      final createdAt = agreementData['createdAt'] != null 
          ? (agreementData['createdAt'] as Timestamp).toDate() 
          : DateTime.now();
      
      // Get the acceptance/confirmation timestamp (NOW - when executed)
      final confirmedAt = DateTime.now(); // Legal execution moment
      
      final pdfPath = await AgreementPdfGenerator.generateAgreementPdf(
        agreementId: widget.agreementId,
        agreementTitle: agreementData['agreementTitle'] as String?, // Preserve custom title
        workerName: updatedWorkerData['name'] ?? '[Name not set]', // Use UPDATED data
        workerPhone: updatedWorkerData['phone'],
        workerPincode: updatedWorkerData['pincode'],
        workerState: updatedWorkerData['state'],
        workerCity: updatedWorkerData['city'],
        workerAddress: updatedWorkerData['address'],
        clientName: updatedClientData['name'] ?? '[Name not set]', // Use UPDATED data
        clientPhone: updatedClientData['phone'],
        clientPincode: updatedClientData['pincode'],
        clientState: updatedClientData['state'],
        clientCity: updatedClientData['city'],
        clientAddress: updatedClientData['address'],
        jobDescription: agreementData['jobDescription'],
        completionDate: completionDate, // Can be null
        scopeOfWork: List<String>.from(agreementData['scope'] ?? []),
        totalAmount: (agreementData['amount'] as num).toDouble(),
        paymentType: agreementData['paymentTerms'] ?? 'full',
        advanceAmount: agreementData['advanceAmount'] != null 
            ? (agreementData['advanceAmount'] as num).toDouble() 
            : null,
        paymentMilestones: (agreementData['paymentMilestones'] as List?)?.map((m) {
          // Handle expectedDate - could be Timestamp or String
          DateTime expectedDate;
          final dateValue = m['expectedDate'];
          if (dateValue is Timestamp) {
            expectedDate = dateValue.toDate();
          } else if (dateValue is String) {
            expectedDate = DateTime.parse(dateValue);
          } else {
            expectedDate = DateTime.now(); // Fallback
          }
          
          return {
            'name': m['name'],
            'amount': m['amount'],
            'expectedDate': expectedDate,
            'description': m['description'] ?? '',
          };
        }).toList(),
        createdAt: createdAt,
        confirmedAt: confirmedAt, // Pass the execution date
        workerMetadata: workerMetadata,
        clientMetadata: clientMetadata,
        certificate65B: certificate65B,
        creatorRole: creatorRole ?? 'worker',
      );
      
      //8. Copy the generated PDF to the standard cache location
      print('💾 Caching updated PDF locally...');
      final appDir = await getApplicationDocumentsDirectory();
      final cachedPath = '${appDir.path}/${widget.agreementId}.pdf';
      final pdfFile = File(pdfPath);
      await pdfFile.copy(cachedPath);
      print('✅ Cached at: $cachedPath');
      
      // 9. Upload new PDF to Firebase Storage
      print('☁️ Uploading regenerated PDF to Firebase Storage...');
      final file = File(pdfPath);
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('agreements/${widget.agreementId}.pdf');
      await storageRef.putFile(file);
      final pdfUrl = await storageRef.getDownloadURL();
      
      // 10. Update Firestore with: updated party data, consent, new PDF
      print('💾 Updating Firestore...');
      final acceptorConsentField = isAcceptorWorker ? 'workerConsent' : 'clientConsent';
      
      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .update({
        'status': 'active',
        'confirmedAt': FieldValue.serverTimestamp(),
        'worker': updatedWorkerData, // Save UPDATED worker data
        'client': updatedClientData, // Save UPDATED client data
        'legalProof.$acceptorConsentField': acceptorConsentData,
        'legalProof.section65BCertificate': certificate65B,
        'pdfUrl': pdfUrl,
        'pdfPath': pdfPath,
        'pdfUploadedAt': FieldValue.serverTimestamp(),
      });

      print('✅ Agreement accepted with profile data auto-filled!');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Agreement accepted! ✅'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      print('❌ Error accepting agreement: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error accepting agreement: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _rejectAgreement() async {
    // First, confirm rejection
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(LucideIcons.alertTriangle, color: Colors.red, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: const Text(
                'Reject Agreement?',
                style: TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: const Text(
          'Are you sure you want to reject this agreement? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Reject'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // Show PIN verification screen
    final verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => MpinVerificationScreen(
          phoneNumber: widget.userPhone,
          title: 'Verify PIN',
          subtitle: 'Enter your PIN to reject this agreement',
        ),
      ),
    );

    if (verified != true) return;

    // PIN verified, proceed with rejection
    setState(() => _isLoading = true);
    
    try {
      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .update({
        'status': 'rejected',
        'rejectedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Agreement rejected'),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error rejecting agreement: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markWorkComplete() async {
    // Show rating dialog
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _RatingDialog(),
    );

    if (result == null) return;

    // Verify PIN
    final verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => MpinVerificationScreen(
          phoneNumber: widget.userPhone,
          title: 'Verify PIN',
          subtitle: 'Confirm work completion',
        ),
      ),
    );

    if (verified != true) return;

    setState(() => _isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .update({
        'completion.client.markedComplete': true,
        'completion.client.markedAt': FieldValue.serverTimestamp(),
        'completion.client.rating': result['rating'],
        'completion.client.review': result['review'],
      });

      // Check if both completed
      final doc = await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .get();
      
      final data = doc.data();
      final clientComplete = data?['completion']?['client']?['markedComplete'] ?? false;
      final workerComplete = data?['completion']?['worker']?['confirmedPayment'] ?? false;
      final agreementTitle = data?['agreementTitle'] as String?;
      final worker = data?['worker'] as Map<String, dynamic>?;
      final workerPhone = worker?['phone'] as String?;

      // Only notify worker if they haven't confirmed payment yet
      if (!workerComplete && workerPhone != null) {
        try {
          await NotificationService().notifyWorkMarkedComplete(
            workerPhone: workerPhone,
            agreementId: widget.agreementId,
            agreementTitle: agreementTitle,
          );
          print('✅ Work completed notification sent to worker');
        } catch (e) {
          print('⚠️ Could not send work completed notification: $e');
        }
      }

      if (clientComplete && workerComplete) {
        // Both completed - update status
        await FirebaseFirestore.instance
            .collection('agreements')
            .doc(widget.agreementId)
            .update({'status': 'completed'});
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(clientComplete && workerComplete 
                ? 'Agreement completed! ✅' 
                : 'Work marked as complete! Waiting for payment confirmation.'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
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

  Future<void> _confirmPayment() async {
    // Show payment method dialog
    final paymentMethod = await showDialog<String>(
      context: context,
      builder: (context) => _PaymentMethodDialog(),
    );

    if (paymentMethod == null) return;

    // Verify PIN
    final verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => MpinVerificationScreen(
          phoneNumber: widget.userPhone,
          title: 'Verify PIN',
          subtitle: 'Confirm payment received',
        ),
      ),
    );

    if (verified != true) return;

    setState(() => _isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .update({
        'completion.worker.confirmedPayment': true,
        'completion.worker.confirmedAt': FieldValue.serverTimestamp(),
        'completion.worker.paymentMethod': paymentMethod,
      });

      // Check if both completed
      final doc = await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .get();
      
      final data = doc.data();
      final clientComplete = data?['completion']?['client']?['markedComplete'] ?? false;
      final workerComplete = data?['completion']?['worker']?['confirmedPayment'] ?? false;
      final agreementTitle = data?['agreementTitle'] as String?;
      final client = data?['client'] as Map<String, dynamic>?;
      final clientPhone = client?['phone'] as String?;

      // Only notify client if they haven't marked work complete yet
      if (!clientComplete && clientPhone != null) {
        try {
          await NotificationService().notifyPaymentConfirmed(
            clientPhone: clientPhone,
            agreementId: widget.agreementId,
            agreementTitle: agreementTitle,
          );
          print('✅ Payment confirmed notification sent to client');
        } catch (e) {
          print('⚠️ Could not send payment confirmed notification: $e');
        }
      }

      if (clientComplete && workerComplete) {
        // Both completed - update status
        await FirebaseFirestore.instance
            .collection('agreements')
            .doc(widget.agreementId)
            .update({'status': 'completed'});
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(clientComplete && workerComplete 
                ? 'Agreement completed! ✅' 
                : 'Payment confirmed! Waiting for work completion.'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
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

  Future<void> _reportIssue() async {
    setState(() => _isLoading = true);

    try {
      // Check if user already reported an active (non-resolved) issue for this agreement
      final existingReports = await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .collection('issues')
          .where('reportedBy', isEqualTo: widget.userPhone)
          .where('status', whereIn: ['pending', 'investigating'])
          .get();

      if (existingReports.docs.isNotEmpty) {
        // User already has an active issue reported
        final lastReport = existingReports.docs.first.data();
        final reportedAt = (lastReport['reportedAt'] as Timestamp?)?.toDate();
        final status = lastReport['status'] ?? 'pending';
        
        // Show warning - issue is still under review
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Icon(LucideIcons.alertCircle, color: Colors.orange.shade700, size: 24),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Issue Already Reported'),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'You have already reported an issue for this agreement.',
                    style: TextStyle(fontSize: 14, color: Colors.grey[800]),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(LucideIcons.clock, size: 16, color: Colors.orange.shade700),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Status: ${status == 'investigating' ? 'Under Investigation' : 'Under Review'}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange.shade900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (reportedAt != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Reported on: ${DateFormat('MMM dd, yyyy').format(reportedAt)}',
                            style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          '⚠️ To prevent abuse, you can only report once per agreement. Your issue is being reviewed and typically takes up to 30 days.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.orange.shade800,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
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
        
        setState(() => _isLoading = false);
        return;
      }

      // No existing active report, show dialog to create new report
      final result = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (context) => _ReportIssueDialog(),
      );

      if (result == null) {
        setState(() => _isLoading = false);
        return;
      }

      // Save issue to Firestore
      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .collection('issues')
          .add({
        'reportedBy': widget.userPhone,
        'reportedAt': FieldValue.serverTimestamp(),
        'category': result['category'],
        'description': result['description'],
        'status': 'pending', // pending, investigating, resolved
      });

      // Reload the reported issue to show it in UI
      await _loadReportedIssue();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Issue reported successfully. We\'ll review it within 30 days.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error reporting issue: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _recordPaymentReceived(String milestoneId, String milestoneName, int totalAmount, int alreadyPaid) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _RecordPaymentDialog(
        milestoneName: milestoneName,
        totalAmount: totalAmount,
        alreadyPaid: alreadyPaid,
      ),
    );

    if (result == null) return;

    setState(() => _isLoading = true);

    try {
      final amount = result['amount'] as int;
      final receivedDate = result['date'] as DateTime;
      final method = result['method'] as String;
      final note = result['note'] as String?;

      // Save payment record to Firestore
      final paymentRef = await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .collection('payments')
          .add({
        'milestoneId': milestoneId,
        'amount': amount,
        'receivedAt': Timestamp.fromDate(receivedDate),
        'receivedBy': widget.userPhone,
        'method': method,
        'note': note ?? '',
        'recordedAt': FieldValue.serverTimestamp(),
      });

      // Update milestone paidAmount in agreement document
      final newPaidAmount = alreadyPaid + amount;
      final milestones = _agreementData!['paymentMilestones'] as List;
      final updatedMilestones = milestones.map((m) {
        if (m['id'] == milestoneId) {
          return {...m, 'paidAmount': newPaidAmount};
        }
        return m;
      }).toList();

      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(widget.agreementId)
          .update({
        'paymentMilestones': updatedMilestones,
      });

      // Reload agreement data
      await _loadAgreement();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Payment of ₹$amount recorded successfully!'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error recording payment: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _blockOtherParty(String phone) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _BlockUserDialog(phone: phone),
    );

    if (result == null) return;

    setState(() => _isLoading = true);

    try {
      final reason = result['reason'] as String;
      final note = result['note'] as String?;

      // Add to blocked list
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userPhone)
          .set({
        'blocked_users': {
          phone: {
            'blockedAt': FieldValue.serverTimestamp(),
            'reason': reason,
            'note': note ?? '',
          }
        }
      }, SetOptions(merge: true));

      // Auto-reject the agreement
      await _rejectAgreement();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Blocked $phone and rejected agreement'),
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

  Future<void> _unblockOtherParty(String phone) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Unblock User?'),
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
    if (_agreementData == null) {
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
            'Agreement Details',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: Color(0xFF2563EB)),
        ),
      );
    }

    final data = _agreementData!;
    final status = data['status'] ?? 'unknown';
    final agreementId = data['agreementId'] ?? 'N/A';
    final agreementTitle = data['agreementTitle'] as String?;
    final jobDescription = data['jobDescription'] ?? 'No description';
    final amount = data['amount'] ?? 0;
    final paymentTerms = data['paymentTerms'] ?? 'Not specified';
    final advanceAmount = data['advanceAmount'] ?? 0;
    
    final workerData = data['worker'] ?? {};
    final clientData = data['client'] ?? {};
    
    final workerName = workerData['name'] ?? 'Unknown';
    final workerPhone = workerData['phone'] ?? 'N/A';
    final workerPincode = workerData['pincode'] ?? '';
    final workerState = workerData['state'] ?? '';
    final workerCity = workerData['city'] ?? '';
    final workerAddress = workerData['address'] ?? '';
    
    final clientName = clientData['name'] ?? 'Unknown';
    final clientPhone = clientData['phone'] ?? 'N/A';
    final clientPincode = clientData['pincode'] ?? '';
    final clientState = clientData['state'] ?? '';
    final clientCity = clientData['city'] ?? '';
    final clientAddress = clientData['address'] ?? '';
    
    
    // Format phone numbers - handles both old (no prefix) and new (+91 prefix) formats
    String formatPhone(String phone) {
      if (phone == 'N/A') return phone;
      
      // If already has +91- format, return as is
      if (phone.startsWith('+91-')) return phone;
      
      // If has +91 but no dash, add dash
      if (phone.startsWith('+91')) {
        return phone.substring(0, 3) + '-' + phone.substring(3);
      }
      
      // If just digits (old format), add +91- prefix
      if (RegExp(r'^\d+$').hasMatch(phone)) {
        return '+91-$phone';
      }
      
      // Otherwise just return as is
      return phone;
    }
    
    final formattedWorkerPhone = formatPhone(workerPhone);
    final formattedClientPhone = formatPhone(clientPhone);
    
    final scopeList = List<String>.from(data['scope'] ?? []);
    
    // Dates
    final completionDate = data['completionDate'] is Timestamp
        ? (data['completionDate'] as Timestamp).toDate()
        : null;
    final createdAt = data['createdAt'] is Timestamp
        ? (data['createdAt'] as Timestamp).toDate()
        : null;
    final confirmedAt = data['confirmedAt'] is Timestamp
        ? (data['confirmedAt'] as Timestamp).toDate()
        : null;

    // Check if user is the recipient (other party, not creator)
    String normalizePhone(String phone) {
      String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
      if (digits.startsWith('91') && digits.length > 10) {
        digits = digits.substring(2);
      }
      return digits;
    }
    
    final userPhoneClean = normalizePhone(widget.userPhone);
    final creatorPhone = data['creatorPhone'] as String?;
    final creatorPhoneClean = creatorPhone != null ? normalizePhone(creatorPhone) : '';
    
    // Recipient is anyone who is NOT the creator
    final isRecipient = (userPhoneClean != creatorPhoneClean) && status == 'pending';
    
    print('🔍 Checking recipient status:');
    print('   User phone: ${widget.userPhone} → $userPhoneClean');
    print('   Creator phone: $creatorPhone → $creatorPhoneClean');
    print('   Status: $status');
    print('   Is recipient (not creator): $isRecipient');

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2563EB),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              agreementTitle ?? agreementId,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            if (agreementTitle != null)
              Text(
                agreementId,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.share2, color: Colors.white),
            onPressed: _sharePdf,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Banner
            _buildStatusBanner(status, createdAt, confirmedAt),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Parties Section
                  _buildSectionTitle('Parties to Agreement'),
                  const SizedBox(height: 12),
                  _buildPartyCard(
                    title: 'Service Provider (Worker)',
                    icon: LucideIcons.briefcase,
                    name: workerName,
                    phone: formattedWorkerPhone,
                    pincode: workerPincode,
                    state: workerState,
                    city: workerCity,
                    address: workerAddress,
                    color: const Color(0xFF2563EB),
                  ),
                  const SizedBox(height: 12),
                  _buildPartyCard(
                    title: 'Client',
                    icon: LucideIcons.user,
                    name: clientName,
                    phone: formattedClientPhone,
                    pincode: clientPincode,
                    state: clientState,
                    city: clientCity,
                    address: clientAddress,
                    color: const Color(0xFF059669),
                  ),
                  const SizedBox(height: 24),

                  // Job Details
                  _buildSectionTitle('Job Details'),
                  const SizedBox(height: 12),
                  _buildInfoCard([
                    _buildInfoRow('Description', jobDescription),
                    _buildInfoRow(
                      'Completion Date',
                      completionDate != null
                          ? DateFormat('MMMM dd, yyyy').format(completionDate)
                          : 'Within reasonable time',
                    ),
                  ]),
                  const SizedBox(height: 24),

                  // Scope of Work
                  _buildSectionTitle('Scope of Work'),
                  const SizedBox(height: 12),
                  _buildInfoCard([
                    ...scopeList.map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                LucideIcons.checkCircle,
                                size: 16,
                                color: Color(0xFF059669),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ),
                            ],
                          ),
                        )),
                  ]),
                  const SizedBox(height: 24),

                  // Payment Details
                  _buildSectionTitle('Payment Details'),
                  const SizedBox(height: 12),
                  _buildInfoCard([
                    _buildInfoRow('Total Amount', '₹$amount'),
                    _buildInfoRow('Payment Structure', 
                      paymentTerms == 'full' ? 'Full Payment' :
                      paymentTerms == 'advance' ? 'Advance + Balance' :
                      paymentTerms == 'custom' ? 'Custom Plan' :
                      paymentTerms
                    ),
                    if (paymentTerms == 'advance' && advanceAmount > 0) ...[
                      _buildInfoRow('Advance Amount', '₹$advanceAmount'),
                      _buildInfoRow('Balance Due', '₹${amount - advanceAmount}'),
                    ],
                  ]),
                  
                  // Payment Milestones (for custom plans)
                  if (paymentTerms == 'custom') ...[
                    const SizedBox(height: 16),
                    _buildPaymentMilestones(_agreementData!['paymentMilestones'] as List?),
                  ],
                  
                  const SizedBox(height: 24),

                  // PDF Actions
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _openPdf,
                          icon: const Icon(LucideIcons.eye, size: 18),
                          label: const Text('View PDF'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: Color(0xFF2563EB)),
                            foregroundColor: const Color(0xFF2563EB),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _sharePdf,
                          icon: const Icon(LucideIcons.share2, size: 18),
                          label: const Text('Share PDF'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            backgroundColor: const Color(0xFF2563EB),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Accept/Reject Buttons (for pending agreements where user is recipient)
                  if (isRecipient) ...[
                    const SizedBox(height: 16),
                    const Divider(height: 32),
                    
                    // Action Required Banner
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFF59E0B)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              LucideIcons.alertCircle,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Action Required',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF92400E),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Review and respond to this agreement',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey[700],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Hint: View PDF first (shown until PDF is viewed)
                    if (!_hasViewedPdf)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.info,
                              color: Colors.blue.shade700,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Please view the PDF document before accepting',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.blue.shade900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    if (!_hasViewedPdf) const SizedBox(height: 16),
                    
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isLoading ? null : _rejectAgreement,
                            icon: const Icon(LucideIcons.x, size: 18),
                            label: const Text('Reject'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: const BorderSide(color: Colors.red),
                              foregroundColor: Colors.red,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Tooltip(
                            message: _hasViewedPdf 
                                ? '' 
                                : 'Please view the PDF before accepting',
                            child: FilledButton.icon(
                              onPressed: (_isLoading || !_hasViewedPdf) 
                                  ? null 
                                  : _acceptAgreement,
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(LucideIcons.check, size: 18),
                              label: const Text('Accept'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                backgroundColor: const Color(0xFF059669),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    
                    // Block/Unblock Option (for pending agreements)
                    const SizedBox(height: 12),
                    StreamBuilder<DocumentSnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('users')
                          .doc(widget.userPhone)
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const SizedBox.shrink();
                        }

                        final userData = snapshot.data?.data() as Map<String, dynamic>?;
                        final blockedUsers = userData?['blocked_users'] as Map<String, dynamic>? ?? {};
                        
                        // Get other party's phone
                        final String normalizedUserPhone = normalizePhone(widget.userPhone);
                        final String normalizedWorkerPhone = normalizePhone(workerPhone.toString());
                        final String normalizedClientPhone = normalizePhone(clientPhone.toString());
                        final bool isClient = normalizedUserPhone == normalizedClientPhone;
                        final String otherPartyPhone = isClient ? workerPhone.toString() : clientPhone.toString();
                        
                        // Check if other party is blocked
                        final isBlocked = blockedUsers.keys.any((phone) {
                          final normalized = normalizePhone(phone);
                          final otherNormalized = normalizePhone(otherPartyPhone);
                          return normalized == otherNormalized;
                        });

                        return SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _isLoading 
                                ? null 
                                : () => isBlocked 
                                    ? _unblockOtherParty(otherPartyPhone)
                                    : _blockOtherParty(otherPartyPhone),
                            icon: Icon(
                              isBlocked ? LucideIcons.shieldOff : LucideIcons.shield,
                              size: 18,
                            ),
                            label: Text(isBlocked ? 'Unblock User' : 'Block & Reject'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(color: isBlocked ? Colors.orange : Colors.red.shade700),
                              foregroundColor: isBlocked ? Colors.orange : Colors.red.shade700,
                            ),
                          ),
                        );
                      },
                    ),
                  ],

                  // Completion buttons for active agreements
                  if (status == 'active') ...[
                    const SizedBox(height: 16),
                    const Divider(height: 32),
                    
                    // Get completion status
                    Builder(
                      builder: (context) {
                        final completion = data['completion'] as Map<String, dynamic>?;
                        final clientComplete = completion?['client']?['markedComplete'] ?? false;
                        final workerComplete = completion?['worker']?['confirmedPayment'] ?? false;
                        
                        // Determine user role
                        String normalizePhone(String phone) {
                          String digits = phone.replaceAll(RegExp(r'[^\d]'), '');
                          if (digits.startsWith('91') && digits.length > 10) {
                            digits = digits.substring(2);
                          }
                          return digits;
                        }
                        
                        final userPhoneClean = normalizePhone(widget.userPhone);
                        final clientPhoneClean = normalizePhone(clientPhone.toString());
                        final workerPhoneClean = normalizePhone(workerPhone.toString());
                        final isClient = userPhoneClean == clientPhoneClean;
                        
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Status indicators
                            if (isClient) ...[
                              Row(
                                children: [
                                  Icon(
                                    workerComplete ? LucideIcons.checkCircle : LucideIcons.clock,
                                    size: 16,
                                    color: workerComplete ? Colors.green : Colors.orange,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    workerComplete 
                                        ? 'Worker confirmed payment received' 
                                        : 'Waiting for payment confirmation',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                ],
                              ),
                              if (!clientComplete) ...[
                                const SizedBox(height: 16),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: _isLoading ? null : _markWorkComplete,
                                    icon: const Icon(LucideIcons.checkCircle, size: 18),
                                    label: const Text('Mark Work as Completed'),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      backgroundColor: const Color(0xFF059669),
                                    ),
                                  ),
                                ),
                              ] else ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(
                                      LucideIcons.checkCircle,
                                      size: 16,
                                      color: Colors.green,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'You marked work as complete',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.green[700],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ] else ...[
                              // Worker view
                              Row(
                                children: [
                                  Icon(
                                    clientComplete ? LucideIcons.checkCircle : LucideIcons.clock,
                                    size: 16,
                                    color: clientComplete ? Colors.green : Colors.orange,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    clientComplete 
                                        ? 'Client marked work as complete' 
                                        : 'Work in progress',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                ],
                              ),
                              if (!workerComplete) ...[
                                const SizedBox(height: 16),
                                
                                // Check if all milestones are paid (for custom payment plans)
                                Builder(
                                  builder: (context) {
                                    final paymentTerms = data['paymentTerms'] ?? 'full';
                                    bool allMilestonesPaid = true;
                                    int totalAmount = data['amount'] ?? 0;
                                    int paidAmount = 0;
                                    
                                    if (paymentTerms == 'custom') {
                                      final milestones = data['paymentMilestones'] as List?;
                                      if (milestones != null && milestones.isNotEmpty) {
                                        paidAmount = milestones.fold<int>(0, (sum, m) => 
                                          sum + ((m as Map<String, dynamic>)['paidAmount'] as int? ?? 0)
                                        );
                                        totalAmount = milestones.fold<int>(0, (sum, m) => 
                                          sum + ((m as Map<String, dynamic>)['amount'] as int? ?? 0)
                                        );
                                        allMilestonesPaid = paidAmount >= totalAmount;
                                      }
                                    }
                                    
                                    final remainingAmount = totalAmount - paidAmount;
                                    
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        SizedBox(
                                          width: double.infinity,
                                          child: FilledButton.icon(
                                            onPressed: (_isLoading || !allMilestonesPaid) ? null : _confirmPayment,
                                            icon: const Icon(LucideIcons.banknote, size: 18),
                                            label: Text(allMilestonesPaid 
                                              ? 'Confirm Payment Received'
                                              : 'Complete All Payments First'
                                            ),
                                            style: FilledButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(vertical: 14),
                                              backgroundColor: const Color(0xFF2563EB),
                                            ),
                                          ),
                                        ),
                                        if (!allMilestonesPaid && paymentTerms == 'custom') ...[
                                          const SizedBox(height: 8),
                                          Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: Colors.orange.shade50,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: Colors.orange.shade200),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(LucideIcons.alertCircle, size: 16, color: Colors.orange.shade700),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    'Remaining payment: ₹$remainingAmount\nAll milestones must be paid before confirming completion.',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.orange.shade900,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                ),
                              ] else ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(
                                      LucideIcons.checkCircle,
                                      size: 16,
                                      color: Colors.green,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'You confirmed payment received',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.green[700],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ],
                        );
                      },
                    ),
                  ],

                  // Report Issue Section (for active agreements)
                  if (status == 'active') ...[
                    const SizedBox(height: 16),
                    const Divider(height: 32),
                    
                    // Show reported issue if exists, otherwise show report button
                    if (_reportedIssue != null) ...[
                      // View Reported Issue
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.flag,
                                  color: Colors.blue.shade700,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Your Reported Issue',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.blue.shade900,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(_reportedIssue!['status'] ?? 'pending'),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _getStatusText(_reportedIssue!['status'] ?? 'pending'),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildIssueRow('Category', _reportedIssue!['category'] ?? 'N/A'),
                            if (_reportedIssue!['reportedAt'] != null) ...[
                              const SizedBox(height: 8),
                              _buildIssueRow(
                                'Reported',
                                DateFormat('MMM dd, yyyy').format(
                                  (_reportedIssue!['reportedAt'] as Timestamp).toDate(),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            const Divider(height: 16),
                            const Text(
                              'Description:',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _reportedIssue!['description'] ?? 'No description',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[700],
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.amber.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(LucideIcons.clock, size: 14, color: Colors.amber.shade700),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Your issue is under review. Typically resolved within 30 days.',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.amber.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      // Report Issue Button
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.orange.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.alertTriangle,
                                  color: Colors.orange.shade700,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Having an Issue?',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.orange.shade900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Report any disputes, payment issues, or work quality concerns',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.orange.shade800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(LucideIcons.lock, size: 12, color: Colors.green.shade700),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Your report is confidential - only visible to admins',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.green.shade700,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            
                            // Real-time Issue Status Display
                            StreamBuilder<QuerySnapshot>(
                              stream: FirebaseFirestore.instance
                                  .collection('agreements')
                                  .doc(widget.agreementId)
                                  .collection('issues')
                                  .where('reportedBy', isEqualTo: widget.userPhone)
                                  .snapshots(),
                              builder: (context, snapshot) {
                                if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                                  final issueDoc = snapshot.data!.docs.first;
                                  final issueData = issueDoc.data() as Map<String, dynamic>;
                                  final status = issueData['status'] ?? 'pending';
                                  final reportedAt = (issueData['reportedAt'] as Timestamp?)?.toDate();
                                  
                                  // Only show if status is pending, hide if resolved
                                  if (status != 'resolved') {
                                    return Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(16),
                                      margin: const EdgeInsets.only(bottom: 12),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade50,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: Colors.orange.shade200,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                LucideIcons.clock,
                                                size: 20,
                                                color: Colors.orange.shade700,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  'Issue Under Review',
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.orange.shade900,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (reportedAt != null) ...[
                                            const SizedBox(height: 8),
                                            Text(
                                              'Reported on ${DateFormat('MMM dd, yyyy').format(reportedAt)}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey[700],
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          Text(
                                            '⏳ Your issue is being reviewed. Typically takes up to 30 days.',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey[800],
                                              height: 1.4,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }
                                }
                                return const SizedBox.shrink();
                              },
                            ),
                            
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _reportIssue,
                                icon: const Icon(LucideIcons.flag, size: 18),
                                label: const Text('Report Issue'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  side: BorderSide(color: Colors.orange.shade700),
                                  foregroundColor: Colors.orange.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
        ), // Close SafeArea
      ),
    );
  }

  Widget _buildStatusBanner(String status, DateTime? createdAt, DateTime? confirmedAt) {
    Color backgroundColor;
    Color textColor;
    IconData icon;
    String statusText;
    String subtitle;

    switch (status) {
      case 'pending':
        backgroundColor = const Color(0xFFFEF3C7);
        textColor = const Color(0xFF92400E);
        icon = LucideIcons.clock;
        statusText = 'PENDING';
        subtitle = createdAt != null
            ? 'Created ${DateFormat('MMM dd, yyyy').format(createdAt)}'
            : 'Awaiting acceptance';
        break;
      case 'active':
        backgroundColor = const Color(0xFFDCFCE7);
        textColor = const Color(0xFF14532D);
        icon = LucideIcons.activity;
        statusText = 'ACTIVE';
        subtitle = confirmedAt != null
            ? 'Confirmed ${DateFormat('MMM dd, yyyy').format(confirmedAt)}'
            : 'In progress';
        break;
      case 'completed':
        backgroundColor = const Color(0xFFDCFCE7);
        textColor = const Color(0xFF14532D);
        icon = LucideIcons.checkCircle;
        statusText = 'COMPLETED';
        subtitle = 'Work finished';
        break;
      case 'rejected':
        backgroundColor = const Color(0xFFFEE2E2);
        textColor = const Color(0xFF7F1D1D);
        icon = LucideIcons.xCircle;
        statusText = 'REJECTED';
        subtitle = 'Agreement was rejected';
        break;
      default:
        backgroundColor = Colors.grey.shade200;
        textColor = Colors.grey.shade800;
        icon = LucideIcons.fileText;
        statusText = status.toUpperCase();
        subtitle = '';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: backgroundColor,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: textColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: textColor, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: textColor.withOpacity(0.8),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Colors.black87,
      ),
    );
  }

  Widget _buildPartyCard({
    required String title,
    required IconData icon,
    required String name,
    required String phone,
    required String pincode,
    required String state,
    required String city,
    required String address,
    required Color color,
  }) {
    // Build location string
    String location = '';
    if (city.isNotEmpty && state.isNotEmpty && pincode.isNotEmpty) {
      location = '$city, $state - $pincode';
    } else if (city.isNotEmpty) {
      // Fallback for old data
      location = city;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildInfoRow('Name', name),
          _buildInfoRow('Phone', phone),
          if (location.isNotEmpty) _buildInfoRow('Location', location),
          if (address.isNotEmpty) _buildInfoRow('Street Address', address, isLast: true),
        ],
      ),
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'investigating':
        return Colors.blue;
      case 'resolved':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'pending':
        return 'Under Review';
      case 'investigating':
        return 'Investigating';
      case 'resolved':
        return 'Resolved';
      default:
        return status.toUpperCase();
    }
  }

  Widget _buildIssueRow(String label, String value) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Colors.black87,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[700],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF6B7280),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.black87,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMilestones(List? milestonesData) {
    if (milestonesData == null || milestonesData.isEmpty) {
      return const SizedBox.shrink();
    }

    final milestones = milestonesData.cast<Map<String, dynamic>>();
    
    // Calculate totals
    final totalAmount = milestones.fold<int>(0, (sum, m) => sum + (m['amount'] as int? ?? 0));
    final paidAmount = milestones.fold<int>(0, (sum, m) => sum + (m['paidAmount'] as int? ?? 0));
    final progress = totalAmount > 0 ? (paidAmount / totalAmount) : 0.0;

    // Check if user is worker
    final workerPhone = _agreementData?['worker']['phone'] ?? '';
    final clientPhone = _agreementData?['client']['phone'] ?? '';
    final String normalizedWorkerPhone = normalizePhone(workerPhone.toString());
    final String normalizedClientPhone = normalizePhone(clientPhone.toString());
    final String normalizedUserPhone = normalizePhone(widget.userPhone);
    final bool isWorker = normalizedWorkerPhone == normalizedUserPhone;
    final bool isClient = normalizedClientPhone == normalizedUserPhone;
    final status = _agreementData?['status'] ?? '';

    // Debug logging
    print('🔍 Payment Milestones - Worker Detection:');
    print('   Worker phone from data: $workerPhone → $normalizedWorkerPhone');
    print('   Client phone from data: $clientPhone → $normalizedClientPhone');
    print('   User phone: ${widget.userPhone} → $normalizedUserPhone');
    print('   Is Worker: $isWorker');
    print('   Is Client: $isClient');
    print('   Status: $status');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Payment Milestones',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${milestones.length}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2563EB),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        
        // Payment Progress Bar
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.blue.shade200),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Payment Progress',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey[700],
                    ),
                  ),
                  Text(
                    '${(progress * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2563EB)),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Paid: ₹$paidAmount',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  Text(
                    'Total: ₹$totalAmount',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ],
          ),
        ),
        
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: milestones.asMap().entries.map((entry) {
              final index = entry.key;
              final milestone = entry.value;
              final isLast = index == milestones.length - 1;
              
              final milestoneId = milestone['id'] ?? 'milestone_$index';
              final name = milestone['name'] ?? 'Milestone ${index + 1}';
              final amount = milestone['amount'] ?? 0;
              final paidAmount = milestone['paidAmount'] ?? 0;
              final description = milestone['description'] ?? '';
              final isPaid = paidAmount >= amount;
              final isPartial = paidAmount > 0 && paidAmount < amount;
              
              DateTime? expectedDate;
              final dateValue = milestone['expectedDate'];
              if (dateValue != null) {
                try {
                  if (dateValue is Timestamp) {
                    // From Firestore - Timestamp object
                    expectedDate = dateValue.toDate();
                  } else if (dateValue is String) {
                    // From cache - ISO8601 string
                    expectedDate = DateTime.parse(dateValue);
                  }
                } catch (e) {
                  print('⚠️ Error parsing expectedDate: $e');
                }
              }

              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status indicator
                      Column(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: isPaid 
                                  ? Colors.green.withOpacity(0.1)
                                  : isPartial
                                      ? Colors.orange.withOpacity(0.1)
                                      : const Color(0xFF2563EB).withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: isPaid
                                  ? const Icon(LucideIcons.checkCircle, size: 16, color: Colors.green)
                                  : isPartial
                                      ? const Icon(LucideIcons.clock, size: 16, color: Colors.orange)
                                      : Container(
                                          width: 12,
                                          height: 12,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF2563EB),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                            ),
                          ),
                          if (!isLast)
                            Container(
                              width: 2,
                              height: 40,
                              color: const Color(0xFFE5E7EB),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      // Milestone details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                if (isPaid)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.green.shade200),
                                    ),
                                    child: Text(
                                      'PAID',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade700,
                                      ),
                                    ),
                                  )
                                else if (isPartial)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade50,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.orange.shade200),
                                    ),
                                    child: Text(
                                      'PARTIAL',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange.shade700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(
                                  isPartial
                                      ? '₹$paidAmount / ₹$amount'
                                      : '₹$amount',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: isPaid ? Colors.green : Colors.black87,
                                  ),
                                ),
                                if (expectedDate != null) ...[
                                  const SizedBox(width: 12),
                                  Icon(LucideIcons.calendar, size: 14, color: Colors.grey[600]),
                                  const SizedBox(width: 4),
                                  Text(
                                    DateFormat('MMM dd, yyyy').format(expectedDate),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (description.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                description,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                            
                            // Record Payment Button (Worker only, active agreements, not fully paid)
                            if (isWorker && status == 'active' && !isPaid) ...[
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => _recordPaymentReceived(milestoneId, name, amount, paidAmount),
                                  icon: const Icon(LucideIcons.indianRupee, size: 16),
                                  label: Text(isPartial ? 'Record Additional Payment' : 'Record Payment Received'),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    side: const BorderSide(color: Color(0xFF059669)),
                                    foregroundColor: const Color(0xFF059669),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!isLast) const SizedBox(height: 12),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

// Rating Dialog Widget
class _RatingDialog extends StatefulWidget {
  @override
  State<_RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<_RatingDialog> {
  int _rating = 0;
  final _reviewController = TextEditingController();

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Rate Service Provider'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('How was your experience?'),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(5, (index) {
              final isSelected = index < _rating;
              return GestureDetector(
                onTap: () => setState(() => _rating = index + 1),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Filled star (golden/yellow fill)
                      Icon(
                        Icons.star, // This is FILLED
                        color: isSelected 
                            ? const Color(0xFFFFD700) // Golden yellow fill
                            : Colors.grey[300],
                        size: 32,
                      ),
                      // Outlined star (black border on top)
                      Icon(
                        Icons.star_border, // This is just the OUTLINE
                        color: isSelected ? Colors.black : Colors.grey[600],
                        size: 32,
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _reviewController,
            decoration: const InputDecoration(
              labelText: 'Review (optional)',
              hintText: 'Share your experience...',
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
            maxLength: 200,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _rating > 0
              ? () => Navigator.pop(context, {
                    'rating': _rating,
                    'review': _reviewController.text.trim().isEmpty
                        ? null
                        : _reviewController.text.trim(),
                  })
              : null,
          child: const Text('Submit'),
        ),
      ],
    );
  }
}

// Payment Method Dialog Widget
class _PaymentMethodDialog extends StatefulWidget {
  @override
  State<_PaymentMethodDialog> createState() => _PaymentMethodDialogState();
}

class _PaymentMethodDialogState extends State<_PaymentMethodDialog> {
  String _selectedMethod = 'cash';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Payment Method'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('How did you receive payment?'),
          const SizedBox(height: 16),
          RadioListTile<String>(
            title: const Text('Cash'),
            value: 'cash',
            groupValue: _selectedMethod,
            onChanged: (value) => setState(() => _selectedMethod = value!),
          ),
          RadioListTile<String>(
            title: const Text('UPI'),
            value: 'upi',
            groupValue: _selectedMethod,
            onChanged: (value) => setState(() => _selectedMethod = value!),
          ),
          RadioListTile<String>(
            title: const Text('Bank Transfer'),
            value: 'bank',
            groupValue: _selectedMethod,
            onChanged: (value) => setState(() => _selectedMethod = value!),
          ),
          RadioListTile<String>(
            title: const Text('Other'),
            value: 'other',
            groupValue: _selectedMethod,
            onChanged: (value) => setState(() => _selectedMethod = value!),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selectedMethod),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}

// Report Issue Dialog Widget
class _ReportIssueDialog extends StatefulWidget {
  @override
  State<_ReportIssueDialog> createState() => _ReportIssueDialogState();
}

class _ReportIssueDialogState extends State<_ReportIssueDialog> {
  String _selectedCategory = 'Payment Dispute';
  final TextEditingController _descriptionController = TextEditingController();

  final List<String> _categories = [
    'Payment Dispute',
    'Work Quality Issue',
    'Fraud/Scam',
    'Agreement Violation',
    'Other',
  ];

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(LucideIcons.flag, color: Colors.orange.shade700, size: 24),
          const SizedBox(width: 12),
          const Text('Report Issue'),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Issue Category',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCategory,
                  isExpanded: true,
                  items: _categories.map((category) {
                    return DropdownMenuItem(
                      value: category,
                      child: Text(category),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => _selectedCategory = value!),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Description',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _descriptionController,
              maxLines: 4,
              maxLength: 500,
              decoration: InputDecoration(
                hintText: 'Describe the issue in detail...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.shield, size: 16, color: Colors.green.shade700),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      '🔒 Confidential: Only visible to you and admins. The other party cannot see this report.',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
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
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_descriptionController.text.trim().isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Please describe the issue')),
              );
              return;
            }
            Navigator.pop(context, {
              'category': _selectedCategory,
              'description': _descriptionController.text.trim(),
            });
          },
          style: FilledButton.styleFrom(
            backgroundColor: Colors.orange.shade700,
          ),
          child: const Text('Submit Report'),
        ),
      ],
    );
  }
}
// Record Payment Dialog Widget
class _RecordPaymentDialog extends StatefulWidget {
  final String milestoneName;
  final int totalAmount;
  final int alreadyPaid;

  const _RecordPaymentDialog({
    required this.milestoneName,
    required this.totalAmount,
    required this.alreadyPaid,
  });

  @override
  State<_RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends State<_RecordPaymentDialog> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  String _selectedMethod = 'cash';

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int get _remainingAmount => widget.totalAmount - widget.alreadyPaid;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(LucideIcons.indianRupee, color: Colors.green.shade700, size: 24),
          const SizedBox(width: 12),
          const Expanded(child: Text('Record Payment Received')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.milestoneName,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Total: ₹${widget.totalAmount} • Remaining: ₹$_remainingAmount',
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
            ),
            const SizedBox(height: 16),
            const Text('Amount Received', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: 'Enter amount',
                prefixText: '₹ ',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Received On', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            InkWell(
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (date != null) {
                  setState(() => _selectedDate = date);
                }
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.calendar, size: 16),
                    const SizedBox(width: 8),
                    Text(DateFormat('MMM dd, yyyy').format(_selectedDate)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Payment Method', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Cash'),
                  selected: _selectedMethod == 'cash',
                  onSelected: (selected) => setState(() => _selectedMethod = 'cash'),
                ),
                ChoiceChip(
                  label: const Text('UPI'),
                  selected: _selectedMethod == 'upi',
                  onSelected: (selected) => setState(() => _selectedMethod = 'upi'),
                ),
                ChoiceChip(
                  label: const Text('Bank'),
                  selected: _selectedMethod == 'bank',
                  onSelected: (selected) => setState(() => _selectedMethod = 'bank'),
                ),
                ChoiceChip(
                  label: const Text('Other'),
                  selected: _selectedMethod == 'other',
                  onSelected: (selected) => setState(() => _selectedMethod = 'other'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Note (Optional)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            TextField(
              controller: _noteController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Add any notes...',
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
            final amount = int.tryParse(_amountController.text);
            if (amount == null || amount <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Please enter valid amount')),
              );
              return;
            }
            
            if (amount > _remainingAmount) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Amount cannot exceed remaining ₹$_remainingAmount')),
              );
              return;
            }
            
            Navigator.pop(context, {
              'amount': amount,
              'date': _selectedDate,
              'method': _selectedMethod,
              'note': _noteController.text.trim(),
            });
          },
          style: FilledButton.styleFrom(
            backgroundColor: Colors.green,
          ),
          child: const Text('Record Payment'),
        ),
      ],
    );
  }
}

// Block User Dialog
class _BlockUserDialog extends StatefulWidget {
  final String phone;

  const _BlockUserDialog({required this.phone});

  @override
  State<_BlockUserDialog> createState() => _BlockUserDialogState();
}

class _BlockUserDialogState extends State<_BlockUserDialog> {
  String _selectedReason = 'bad_experience';
  final _noteController = TextEditingController();

  @override
  void dispose() {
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
          const Text('Block & Reject'),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Block ${widget.phone}?'),
            const SizedBox(height: 12),
            const Text(
              'This will reject the agreement and block this user.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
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
                DropdownMenuItem(value: 'bad_experience', child: Text('Bad Experience')),
                DropdownMenuItem(value: 'spam', child: Text('Spam/Unwanted')),
                DropdownMenuItem(value: 'fraud', child: Text('Fraud/Scam')),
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
                hintText: 'Add any details...',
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
            Navigator.pop(context, {
              'reason': _selectedReason,
              'note': _noteController.text.trim(),
            });
          },
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          child: const Text('Block & Reject'),
        ),
      ],
    );
  }
}


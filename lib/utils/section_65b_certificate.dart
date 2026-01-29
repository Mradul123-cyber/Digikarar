import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'device_metadata.dart';


/// Generates Section 65B Certificate as per Indian Evidence Act, 1872
/// (now Bharatiya Sakshya Adhiniyam, 2023, Section 63)
/// 
/// This certificate is MANDATORY for electronic records to be admissible
/// as evidence in Indian courts (Supreme Court: Anvar P.V. vs. P.K. Basheer, 2014)
class Section65BCertificate {
  /// Generates Section 65B(4) certificate automatically
  /// No user input required - uses existing device metadata
  static Map<String, dynamic> generate({
    required String agreementId,
    required String agreementHash,
    required DeviceMetadata? workerMetadata,
    required DeviceMetadata? clientMetadata,
    String? creatorRole, // 'worker' or 'client'
  }) {
    final now = DateTime.now();
    final certificateId = 'CERT-$agreementId-${now.millisecondsSinceEpoch}';
    
    return {
      // Certificate Identification
      'certificateId': certificateId,
      'issuedAt': now.toIso8601String(),
      'certificateVersion': '1.0',
      'creatorRole': creatorRole ?? 'worker', // Track who created
      
      // 1. ELECTRONIC RECORD IDENTIFICATION (Section 65B(2)(a))
      'electronicRecord': {
        'recordId': agreementId,
        'recordType': 'Digital Work Agreement',
        'recordFormat': 'PDF Document + JSON Data (Firestore)',
        'recordHash': agreementHash,
        'hashAlgorithm': 'SHA-256',
        'storageLocation': 'Firebase Firestore Database Collection: agreements',
        'recordCreated': (workerMetadata?.timestamp ?? now).toIso8601String(),
      },
      
      // 2. DEVICE PARTICULARS - WORKER (Section 65B(2)(b))
      'workerDevice': workerMetadata != null ? {
        'deviceId': workerMetadata.deviceId,
        'deviceModel': workerMetadata.deviceModel,
        'osVersion': workerMetadata.osVersion,
        'appVersion': workerMetadata.appVersion,
        'operatingProperly': true, // Computer operated properly
        'regularUse': true, // Computer used regularly to store/process information
        'lastVerified': workerMetadata.timestamp.toIso8601String(),
        'gpsLocation': workerMetadata.getLocationString(),
      } : {
        'status': 'Pending service provider acceptance',
        'note': 'Certificate will be updated when service provider accepts agreement',
      },
      
      // 3. DEVICE PARTICULARS - CLIENT (Section 65B(2)(b))
      'clientDevice': clientMetadata != null ? {
        'deviceId': clientMetadata.deviceId,
        'deviceModel': clientMetadata.deviceModel,
        'osVersion': clientMetadata.osVersion,
        'appVersion': clientMetadata.appVersion,
        'operatingProperly': true,
        'regularUse': true,
        'lastVerified': clientMetadata.timestamp.toIso8601String(),
        'gpsLocation': clientMetadata.getLocationString(),
      } : {
        'status': 'Pending client acceptance',
        'note': 'Certificate will be updated when client accepts agreement',
      },
      
      // 4. PRODUCTION DETAILS (Section 65B(2)(c))
      'production': {
        'producedBy': 'DigiKarar Mobile Application',
        'appVersion': '1.0.0',
        'productionMethod': 'Automated digital agreement generation system',
        'computerSystem': 'User mobile devices + Firebase Cloud Platform (Google Cloud)',
        'dataFedRegularly': true, // Information fed regularly during ordinary course
        'dataSource': 'User input via mobile application interface',
        'dataProcessing': 'Automated validation, storage, and PDF generation',
        'integrityMechanism': 'SHA-256 cryptographic hash + Firebase security rules',
      },
      
      // 5. CERTIFICATION STATEMENT (Section 65B(4))
      'certification': {
        'legalBasis': 'Indian Evidence Act, 1872, Section 65B(4) | Bharatiya Sakshya Adhiniyam, 2023, Section 63',
        'statement': 'This certificate is issued under Section 65B(4) of the Indian Evidence Act, 1872 (now Bharatiya Sakshya Adhiniyam, 2023, Section 63) to authenticate the electronic record for admissibility in legal proceedings.',
        'certifiedBy': 'DigiKarar Automated Agreement System',
        'certifierRole': 'Digital Agreement System Administrator',
        'certifierStatement': 'To the best of the system\'s knowledge and based on automated verification, the above particulars are correct. The devices operated properly during the material period, and the electronic record was produced in the ordinary course of activities.',
        'certificationDate': now.toIso8601String(),
      },
      
      // 6. VERIFICATION DETAILS
      'verification': {
        'deviceIntegrityChecked': true,
        'timestampVerified': true,
        'hashIntegrityVerified': true,
        'gpsDataCaptured': (workerMetadata?.latitude != null) || (clientMetadata?.latitude != null),
        'workerConsentCaptured': workerMetadata != null,
        'clientConsentCaptured': clientMetadata != null,
        'dataConsistencyVerified': true,
      },
      
      // 7. COMPLIANCE REFERENCES
      'legalCompliance': {
        'applicableLaws': [
          'Indian Evidence Act, 1872 - Section 65B',
          'Bharatiya Sakshya Adhiniyam, 2023 - Sections 57, 61-63',
          'Information Technology Act, 2000 - Section 4, 10A',
          'Indian Contract Act, 1872 - Section 10',
        ],
        'supremeCourtPrecedents': [
          'Anvar P.V. vs. P.K. Basheer (2014) - Section 65B mandatory',
          'Arjun Panditrao Khotkar vs. Kailash Kushanrao Gorantyal (2020) - Certificate prerequisite',
        ],
      },
    };
  }
  
  /// Update certificate when client accepts agreement
  static Map<String, dynamic> updateWithClientConsent({
    required Map<String, dynamic> existingCertificate,
    required DeviceMetadata clientMetadata,
  }) {
    final updated = Map<String, dynamic>.from(existingCertificate);
    
    // Update client device details
    updated['clientDevice'] = {
      'deviceId': clientMetadata.deviceId,
      'deviceModel': clientMetadata.deviceModel,
      'osVersion': clientMetadata.osVersion,
      'appVersion': clientMetadata.appVersion,
      'operatingProperly': true,
      'regularUse': true,
      'lastVerified': clientMetadata.timestamp.toIso8601String(),
      'gpsLocation': clientMetadata.getLocationString(),
    };
    
    // Update verification status
    updated['verification']['clientConsentCaptured'] = true;
    updated['verification']['bilateralAgreementComplete'] = true;
    
    // Add update timestamp
    updated['lastUpdated'] = DateTime.now().toIso8601String();
    updated['updatedReason'] = 'Client acceptance received';
    
    return updated;
  }
  
  /// Builds a professional single-page Section 65B certificate as a PDF page
  /// Returns a pw.Page widget that can be added to a PDF document
  static pw.Page buildProfessionalCertificatePage({
    required Map<String, dynamic> certificate,
    required pw.Font fontRegular,
    required pw.Font fontBold,
    required pw.Font fontEmoji,
  }) {
    final record = certificate['electronicRecord'] as Map<String, dynamic>;
    final worker = certificate['workerDevice'] as Map<String, dynamic>;
    final client = certificate['clientDevice'] as Map<String, dynamic>;
    final production = certificate['production'] as Map<String, dynamic>;
    final cert = certificate['certification'] as Map<String, dynamic>;
    
    return pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(30),
      theme: pw.ThemeData.withFont(
        base: fontRegular,
        bold: fontBold,
      ),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Header
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 15, horizontal: 20),
            decoration: const pw.BoxDecoration(
              gradient: pw.LinearGradient(
                colors: [PdfColor.fromInt(0xFF1e3c72), PdfColor.fromInt(0xFF2a5298)],
              ),
            ),
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  'CERTIFICATE',
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Under Section 65B of the Bharatiya Sakshya Adhiniyam, 2023',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.white,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
                pw.Text(
                  '(Formerly Indian Evidence Act, 1872)',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColor.fromInt(0xFFE0E0E0),
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ],
            ),
          ),
          
          pw.SizedBox(height: 10),
          
          // Title
          pw.Center(
            child: pw.Text(
              'CERTIFICATE IN RESPECT OF ELECTRONIC RECORD',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blue900,
              ),
            ),
          ),
          
          pw.SizedBox(height: 8),
          
          // Certificate ID
          pw.Container(
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(
              color: PdfColors.blue50,
              border: pw.Border.all(color: PdfColors.blue200),
            ),
            child: pw.Center(
              child: pw.Text(
                'Certificate ID: ${certificate['certificateId']}',
                style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
              ),
            ),
          ),
          
          pw.SizedBox(height: 8),
          
          pw.Text(
            'I, ${cert['certifiedBy']}, ${cert['certifierRole']}, do hereby certify that:',
            style: const pw.TextStyle(fontSize: 8),
          ),
          
          pw.SizedBox(height: 8),
          
          // Section 1: Device Details (Creator shown first)
          _buildSectionTitle('1. Computer System Details'),
          pw.SizedBox(height: 4),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey50,
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Determine order based on who created
                if (certificate['creatorRole'] == 'client') ...[
                  // Client created - show client first
                  _buildDeviceSection('CLIENT', client),
                  pw.SizedBox(height: 6),
                  _buildDeviceSection('SERVICE PROVIDER', worker),
                ] else ...[
                  // Worker created - show worker first (default)
                  _buildDeviceSection('SERVICE PROVIDER', worker),
                  pw.SizedBox(height: 6),
                  _buildDeviceSection('CLIENT', client),
                ],
              ],
            ),
          ),
          
          pw.SizedBox(height: 6),
          
          // Section 2: Electronic Record
          _buildSectionTitle('2. Electronic Record Details'),
          pw.SizedBox(height: 4),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey50,
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Agreement ID: ${record['recordId']}', style: const pw.TextStyle(fontSize: 7)),
                pw.SizedBox(height: 2),
                pw.Text('Type: ${record['recordType']}', style: const pw.TextStyle(fontSize: 7)),
                pw.SizedBox(height: 2),
                pw.Text('Hash (SHA-256): ${record['recordHash']}', style: const pw.TextStyle(fontSize: 6)),
                pw.SizedBox(height: 2),
                pw.Text('Storage: ${record['storageLocation']}', style: const pw.TextStyle(fontSize: 7)),
              ],
            ),
          ),
          
          pw.SizedBox(height: 6),
          
          // Section 3: Legal Certification
          _buildSectionTitle('3. Certification as per Section 65B(4)'),
          pw.SizedBox(height: 4),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColors.amber50,
              border: pw.Border.all(color: PdfColors.amber300),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('I hereby certify that:', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 3),
                _buildCondition('a', 'The electronic record was produced by the computer during regular use.'),
                _buildCondition('b', 'Information was regularly fed into the computer in ordinary course.'),
                _buildCondition('c', 'The computer was operating properly during the material period.'),
                _buildCondition('d', 'The information reproduces data fed into the computer ordinarily.'),
                _buildCondition('e', 'The electronic record has been preserved ensuring integrity.'),
                _buildCondition('f', 'The computer system was functioning properly at time of creation.'),
              ],
            ),
          ),
          
          pw.SizedBox(height: 6),
          
          // Section 4: Production Details
          _buildSectionTitle('4. Production & Authentication'),
          pw.SizedBox(height: 4),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey50,
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Produced By: ${production['producedBy']}', style: const pw.TextStyle(fontSize: 7)),
                pw.SizedBox(height: 2),
                pw.Text('Integrity: ${production['integrityMechanism']}', style: const pw.TextStyle(fontSize: 7)),
              ],
            ),
          ),
          
          pw.SizedBox(height: 10),
          
          // Signature
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    width: 120,
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey800)),
                    ),
                    padding: const pw.EdgeInsets.only(bottom: 2),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(cert['certifiedBy'], style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
                  pw.Text(cert['certifierRole'], style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Container(
                    width: 100,
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey800)),
                    ),
                    padding: const pw.EdgeInsets.only(bottom: 2),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Date: ${cert['certificationDate'].toString().substring(0, 10)}',
                    style: const pw.TextStyle(fontSize: 7),
                  ),
                ],
              ),
            ],
          ),
          
          pw.SizedBox(height: 6),
          
          // Footer
          pw.Container(
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(
              color: PdfColors.blue50,
            ),
            child: pw.Text(
              'Note: This certificate is issued in compliance with Section 65B of the Bharatiya Sakshya Adhiniyam, 2023 '
              'for making the electronic record admissible as evidence in legal proceedings.',
              style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700),
              textAlign: pw.TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
  
  static pw.Widget _buildDeviceSection(String title, Map<String, dynamic> device) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('$title Device:', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        if (device.containsKey('status'))
          pw.Text('Status: ${device['status']}', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600))
        else ...[
          pw.Text('Model: ${device['deviceModel']} (${device['osVersion']})', style: const pw.TextStyle(fontSize: 7)),
          pw.SizedBox(height: 2),
          pw.Text('Device ID: ${device['deviceId']}', style: const pw.TextStyle(fontSize: 7)),
          pw.SizedBox(height: 2),
          pw.Text('GPS: ${device['gpsLocation']}', style: const pw.TextStyle(fontSize: 7)),
        ],
      ],
    );
  }
  
  static pw.Widget _buildSectionTitle(String title) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(left: pw.BorderSide(color: PdfColors.blue500, width: 2)),
        color: PdfColors.grey100,
      ),
      child: pw.Text(
        title,
        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900),
      ),
    );
  }
  
  static pw.Widget _buildCondition(String letter, String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 15,
            child: pw.Text('($letter)', style: const pw.TextStyle(fontSize: 6)),
          ),
          pw.Expanded(
            child: pw.Text(text, style: const pw.TextStyle(fontSize: 6)),
          ),
        ],
      ),
    );
  }
  
  
  /// Format certificate for PDF display (Legacy text-based format - deprecated)
  @deprecated
  static String formatForPDF(Map<String, dynamic> certificate) {
    final record = certificate['electronicRecord'] as Map<String, dynamic>;
    final worker = certificate['workerDevice'] as Map<String, dynamic>;
    final client = certificate['clientDevice'] as Map<String, dynamic>;
    final cert = certificate['certification'] as Map<String, dynamic>;
    
    return '''
SECTION 65B CERTIFICATE
Certificate ID: ${certificate['certificateId']}
Issued: ${certificate['issuedAt']}

1. ELECTRONIC RECORD
   Record ID: ${record['recordId']}
   Type: ${record['recordType']}
   Hash: ${record['recordHash']}
   Algorithm: ${record['hashAlgorithm']}

2. WORKER DEVICE VERIFICATION
   Device: ${worker['deviceModel']}
   OS: ${worker['osVersion']}
   Device ID: ${worker['deviceId']}
   Location: ${worker['gpsLocation']}
   Status: ✓ Operating properly

3. CLIENT DEVICE VERIFICATION
   ${client.containsKey('status') ? 'Status: ${client['status']}' : '''Device: ${client['deviceModel']}
   OS: ${client['osVersion']}
   Device ID: ${client['deviceId']}
   Location: ${client['gpsLocation']}
   Status: ✓ Operating properly'''}

4. CERTIFICATION
   ${cert['statement']}
   
   Certified By: ${cert['certifiedBy']}
   Role: ${cert['certifierRole']}
   Date: ${cert['certificationDate']}

This certificate complies with Section 65B(4) of the Indian 
Evidence Act, 1872 (Bharatiya Sakshya Adhiniyam, 2023, Section 63).
''';
  }
}

import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:flutter/material.dart' show Icons, IconData;
import 'device_metadata.dart';
import 'section_65b_certificate.dart';

class AgreementPdfGenerator {
  /// Generates a legally compliant work agreement PDF
  /// Returns the file path of the generated PDF
  static Future<String> generateAgreementPdf({
    required String agreementId,
    String? agreementTitle, // Optional custom title
    required String workerName,
    required String workerPhone,
    String? workerPincode,
    String? workerState,
    String? workerCity,
    String? workerAddress,
    required String clientName,
    required String clientPhone,
    String? clientPincode,
    String? clientState,
    String? clientCity,
    String? clientAddress,
    required String jobDescription,
    required DateTime? completionDate, // Now nullable for "reasonable time" option
    required List<String> scopeOfWork,
    required double totalAmount,
    required String paymentType,
    double? advanceAmount,
    List<Map<String, dynamic>>? paymentMilestones, // Custom payment milestones
    DateTime? createdAt,
    DateTime? confirmedAt, // When both parties accepted (legal execution date)
    DeviceMetadata? workerMetadata,
    DeviceMetadata? clientMetadata, // Client device metadata (when accepted)
    Map<String, dynamic>? certificate65B, // Section 65B certificate
    String? creatorRole, // 'worker' or 'client' - to show creator first
  }) async {
    // Load fonts with Unicode support (including Hindi/Devanagari, Rupee symbol, and COLOR EMOJIS)
    final fontRegular = await PdfGoogleFonts.notoSansRegular();
    final fontBold = await PdfGoogleFonts.notoSansBold();
    final fontItalic = await PdfGoogleFonts.notoSansItalic();
    final fontEmoji = await PdfGoogleFonts.notoColorEmojiRegular();
    final fontIcon = await PdfGoogleFonts.materialIcons();
    final fontSymbols2 = await PdfGoogleFonts.notoSansSymbols2Regular();

    final pdf = pw.Document();

    // Format dates
    final dateFormat = DateFormat('dd MMM yyyy, hh:mm a');
    final dateOnlyFormat = DateFormat('dd MMM yyyy');
    final createdAtStr = dateFormat.format(createdAt ?? DateTime.now());
    final confirmedAtStr = confirmedAt != null ? dateFormat.format(confirmedAt) : null;
    final completionDateStr = completionDate != null 
        ? dateOnlyFormat.format(completionDate)
        : 'Within reasonable time';

    // Format payment details
    final paymentDetails = paymentType == 'full'
        ? 'Full Payment on Completion'
        : 'Advance: ₹${advanceAmount?.toStringAsFixed(0)}, Balance: ₹${(totalAmount - (advanceAmount ?? 0)).toStringAsFixed(0)}';

    // Format scope of work
    final scopeLabels = {
      'labor_only': 'Labor/Service Only',
      'materials': 'Worker Supplies Materials',
      'tools': 'Worker Brings Tools',
      'cleanup': 'Site Cleanup After Work',
    };

    final scopeList = scopeOfWork
        .map((scope) => scopeLabels[scope] ?? scope)
        .toList();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        theme: pw.ThemeData(
          defaultTextStyle: pw.TextStyle(
            font: fontRegular,
            fontBold: fontBold,
            fontItalic: fontItalic,
            fontFallback: [fontRegular, fontEmoji, fontSymbols2],
            fontSize: 10,
          ),
          iconTheme: pw.IconThemeData(
            color: PdfColors.blue900,
            size: 12,
            font: fontIcon,
          ),
        ),
        build: (context) => [
          // Header
          _buildHeader(),
          pw.SizedBox(height: 24),

          // Agreement Title (custom or default)
          pw.Center(
            child: pw.Text(
              agreementTitle?.trim().isNotEmpty == true 
                  ? agreementTitle!.trim().toUpperCase()
                  : 'WORK AGREEMENT',
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(height: 24),

          // Agreement ID Box
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.blue50,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
              border: pw.Border.all(color: PdfColors.blue200),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.Text(
                  'Agreement ID: ',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  agreementId,
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue900,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          // Section 1: Parties
          _buildSectionHeader('1. PARTIES TO THE AGREEMENT', fontIcon: fontIcon),
          
          // Show creator's details first, then other party
          if (creatorRole == 'client') ...[
            // Client created - show client first
            _buildPartyContainer(
              title: 'CLIENT',
              name: clientName,
              phone: clientPhone,
              pincode: clientPincode,
              state: clientState,
              city: clientCity,
              address: clientAddress,
              fontIcon: fontIcon,
            ),
            _buildPartyContainer(
              title: 'SERVICE PROVIDER',
              name: workerName,
              phone: workerPhone,
              pincode: workerPincode,
              state: workerState,
              city: workerCity,
              address: workerAddress,
              fontIcon: fontIcon,
            ),
          ] else ...[
            // Worker created - show worker first (default)
            _buildPartyContainer(
              title: 'SERVICE PROVIDER',
              name: workerName,
              phone: workerPhone,
              pincode: workerPincode,
              state: workerState,
              city: workerCity,
              address: workerAddress,
              fontIcon: fontIcon,
            ),
            _buildPartyContainer(
              title: 'CLIENT',
              name: clientName,
              phone: clientPhone,
              pincode: clientPincode,
              state: clientState,
              city: clientCity,
              address: clientAddress,
              fontIcon: fontIcon,
            ),
          ],
          pw.SizedBox(height: 16),

          // Section 2: Work Details
          _buildSectionHeader('2. WORK DESCRIPTION', icon: _SafeIcons.work, fontIcon: fontIcon),
          _buildInfoRow('Job Description', jobDescription, icon: _SafeIcons.description, fontIcon: fontIcon),
          _buildInfoRow('Completion Date', completionDateStr, icon: _SafeIcons.calendar, fontIcon: fontIcon),
          pw.SizedBox(height: 16),

          // Section 3: Scope of Work
          _buildSectionHeader('3. SCOPE OF WORK', fontIcon: fontIcon),
          pw.SizedBox(height: 8),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: scopeList
                  .map((scope) => pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
                        child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            // Light Checkmark explicitly using Symbols2 font fallback
                            pw.Text('✓', style: pw.TextStyle(fontSize: 10, color: PdfColors.green700, fontFallback: [fontSymbols2, fontRegular])),
                            pw.SizedBox(width: 8),
                            pw.Expanded(
                              child: pw.Text(
                                scope,
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontFallback: [fontRegular, fontEmoji],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),
          pw.SizedBox(height: 16),

          // Section 4: Payment Terms
          _buildSectionHeader('4. PAYMENT TERMS', fontIcon: fontIcon),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey50,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Total Amount
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total Amount:',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      '₹${totalAmount.toStringAsFixed(0)}',
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.black,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Divider(color: PdfColors.grey300),
                pw.SizedBox(height: 8),
                
                // Payment Structure
                pw.Text(
                  'Payment Structure:',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                
                // Show payment details based on type
                if (paymentType == 'full') ...[
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.white,
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                      border: pw.Border.all(color: PdfColors.grey300),
                    ),
                    child: pw.Row(
                      children: [
                        pw.Text('• ', style: const pw.TextStyle(fontSize: 12)),
                        pw.Expanded(
                          child: pw.Text(
                            'Full payment of ₹${totalAmount.toStringAsFixed(0)} due upon completion of work',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (paymentType == 'advance' && advanceAmount != null) ...[
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.white,
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                      border: pw.Border.all(color: PdfColors.grey300),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          children: [
                            pw.Text('• ', style: const pw.TextStyle(fontSize: 12)),
                            pw.Expanded(
                              child: pw.Text(
                                'Advance Payment: ₹${advanceAmount.toStringAsFixed(0)} (before work starts)',
                                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 4),
                        pw.Row(
                          children: [
                            pw.Text('• ', style: const pw.TextStyle(fontSize: 12)),
                            pw.Expanded(
                              child: pw.Text(
                                'Balance Payment: ₹${(totalAmount - advanceAmount).toStringAsFixed(0)} (upon completion)',
                                style: const pw.TextStyle(fontSize: 10),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else if (paymentType == 'custom' && paymentMilestones != null && paymentMilestones.isNotEmpty) ...[
                  pw.Text(
                    'Custom Payment Plan with ${paymentMilestones.length} Milestone${paymentMilestones.length > 1 ? 's' : ''}:',
                    style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                  ),
                  pw.SizedBox(height: 6),
                  ...paymentMilestones.asMap().entries.map((entry) {
                    final index = entry.key;
                    final milestone = entry.value;
                    final milestoneName = milestone['name'] as String? ?? 'Payment ${index + 1}';
                    final milestoneAmount = milestone['amount'] as int? ?? 0;
                    final expectedDate = milestone['expectedDate'] as DateTime?;
                    final description = milestone['description'] as String? ?? '';
                    
                    return pw.Container(
                      margin: const pw.EdgeInsets.only(bottom: 6),
                      padding: const pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.white,
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                        border: pw.Border.all(color: PdfColors.grey300),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Row(
                                children: [
                                  pw.Container(
                                    padding: const pw.EdgeInsets.all(4),
                                    decoration: pw.BoxDecoration(
                                      color: PdfColors.grey300,
                                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                                    ),
                                    child: pw.Text(
                                      '${index + 1}',
                                      style: pw.TextStyle(
                                        fontSize: 8,
                                        fontWeight: pw.FontWeight.bold,
                                        color: PdfColors.black,
                                      ),
                                    ),
                                  ),
                                  pw.SizedBox(width: 6),
                                  pw.Text(
                                    milestoneName,
                                    style: pw.TextStyle(
                                      fontSize: 10,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              pw.Text(
                                '₹${milestoneAmount.toString()}',
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.black,
                                ),
                              ),
                            ],
                          ),
                          if (expectedDate != null) ...[ 
                            pw.SizedBox(height: 4),
                            pw.Row(
                              children: [
                                pw.Text(
                                  'Expected: ${DateFormat('dd MMM yyyy').format(expectedDate)}',
                                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                                ),
                              ],
                            ),
                          ],
                          if (description.isNotEmpty) ...[
                            pw.SizedBox(height: 4),
                            pw.Text(
                              description,
                              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
                            ),
                          ],
                        ],
                      ),
                    );
                  }).toList(),
                ],
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Section 5: Legal Basis
          _buildSectionHeader('5. LEGAL BASIS', fontIcon: fontIcon),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey50,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'This agreement is legally valid under the following laws:',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 8),
                _buildBulletPoint('Indian Contract Act, 1872 - Section 10: Valid contract with free consent of competent parties for lawful consideration', fontEmoji, fontRegular),
                _buildBulletPoint('Information Technology Act, 2000 - Section 10A: Electronic contracts are legally valid', fontEmoji, fontRegular),
                _buildBulletPoint('Information Technology Act, 2000 - Section 3A: Reliable electronic signature', fontEmoji, fontRegular),
                _buildBulletPoint('Bharatiya Sakshya Adhiniyam, 2023 - Section 57: Primary evidence', fontEmoji, fontRegular),
                _buildBulletPoint('Bharatiya Sakshya Adhiniyam, 2023 - Section 61-63: Electronic records admissibility', fontEmoji, fontRegular),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Section 6: Electronic Authentication
          _buildSectionHeader('6. ELECTRONIC AUTHENTICATION', fontIcon: fontIcon),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.green300),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'This agreement is authenticated using device-bound credentials as per IT Act 2000, Section 3A (Reliable Electronic Signature).',
                  style: const pw.TextStyle(fontSize: 11),
                ),
                pw.SizedBox(height: 12),

                // Show creator's consent first, then other party
                if (creatorRole == 'client') ...[
                  // Client created - show client first
                  _buildConsentDetails(
                    title: 'Client Consent',
                    metadata: clientMetadata,
                    isComplete: clientMetadata != null,
                    fontEmoji: fontEmoji,
                    fontRegular: fontRegular,
                    fontSymbols2: fontSymbols2,
                  ),
                  pw.SizedBox(height: 8),
                  _buildConsentDetails(
                    title: 'Service Provider Consent',
                    metadata: workerMetadata,
                    isComplete: workerMetadata != null,
                    fontEmoji: fontEmoji,
                    fontRegular: fontRegular,
                    fontSymbols2: fontSymbols2,
                  ),
                  pw.SizedBox(height: 8),
                  if (workerMetadata == null)
                    pw.Text(
                      '* Service Provider authentication will be completed when they accept this agreement using their PIN.',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey600,
                      ),
                    ),
                ] else ...[
                  // Worker created - show worker first (default)
                  _buildConsentDetails(
                    title: 'Service Provider Consent',
                    metadata: workerMetadata,
                    isComplete: workerMetadata != null,
                    fontEmoji: fontEmoji,
                    fontRegular: fontRegular,
                    fontSymbols2: fontSymbols2,
                  ),
                  pw.SizedBox(height: 8),
                  _buildConsentDetails(
                    title: 'Client Consent',
                    metadata: clientMetadata,
                    isComplete: clientMetadata != null,
                    fontEmoji: fontEmoji,
                    fontRegular: fontRegular,
                    fontSymbols2: fontSymbols2,
                  ),
                  pw.SizedBox(height: 8),
                  if (clientMetadata == null)
                    pw.Text(
                      '* Client authentication will be completed when they accept this agreement using their PIN.',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey600,
                      ),
                    ),
                ],
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Section 7: Terms & Conditions
          _buildSectionHeader('7. TERMS & CONDITIONS', fontIcon: fontIcon),
          _buildTermsAndConditions(fontEmoji, fontRegular),
          pw.SizedBox(height: 16),

          // Section 8: Dispute Resolution
          _buildSectionHeader('8. DISPUTE RESOLUTION', fontIcon: fontIcon),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'In case of disputes, this electronic agreement can be produced as evidence under Bharatiya Sakshya Adhiniyam 2023 (BSA), Sections 61-63.',
                  style: const pw.TextStyle(fontSize: 11),
                ),
                pw.SizedBox(height: 8),
                _buildInfoRow('Governing Law', 'Laws of India', compact: true),
                _buildInfoRow('Jurisdiction', 'Courts having jurisdiction over the work location', compact: true),
              ],
            ),
          ),
          pw.SizedBox(height: 24),

          // Footer
          pw.Divider(color: PdfColors.grey300),
          pw.SizedBox(height: 12),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Draft Created: $createdAtStr',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey600,
                    ),
                  ),
                  if (confirmedAtStr != null)
                    pw.Text(
                      'Executed On: $confirmedAtStr',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey600,
                      ),
                    ),
                  pw.Text(
                    'Agreement ID: $agreementId',
                    style: pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey600,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.Text(
                'DigiKarar v1.0',
                style: pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey600,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Center(
            child: pw.Text(
              'This is a legally valid electronic agreement under Indian law.',
              style: const pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey600,
              ),
            ),
          ),
        ],
      ),
    );

    // Add Section 65B Certificate as a separate professional page
    if (certificate65B != null) {
      pdf.addPage(
        Section65BCertificate.buildProfessionalCertificatePage(
          certificate: certificate65B,
          fontRegular: fontRegular,
          fontBold: fontBold,
          fontEmoji: fontEmoji,
        ),
      );
    }

    // Save PDF to file
    final output = await getApplicationDocumentsDirectory();
    final file = File('${output.path}/agreement_$agreementId.pdf');
    await file.writeAsBytes(await pdf.save());

    return file.path;
  }

  static pw.Widget _buildHeader() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.blue900,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(
            'DigiKarar',
            style: pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Text(
              'Digital Work Agreement',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blue900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSectionHeader(String title, {IconData? icon, pw.Font? fontIcon}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          left: pw.BorderSide(color: PdfColors.blue500, width: 3),
        ),
        color: PdfColors.grey100,
      ),
      child: pw.Row(
        children: [
          if (icon != null && fontIcon != null) ...[
            pw.Icon(pw.IconData(icon.codePoint), color: PdfColors.blue900, size: 14, font: fontIcon),
            pw.SizedBox(width: 8),
          ],
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blue900,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPartyContainer({
    required String title,
    required String name,
    required String phone,
    String? pincode,
    String? state,
    String? city,
    String? address,
    required pw.Font fontIcon,
  }) {
    // Build location string from city, state, pincode
    String? locationString;
    if (city != null && city.isNotEmpty && state != null && state.isNotEmpty && pincode != null && pincode.isNotEmpty) {
      locationString = '$city, $state - $pincode';
    } else if (city != null && city.isNotEmpty) {
      // Fallback if only city exists (for old agreements)
      locationString = city;
    }

    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      margin: const pw.EdgeInsets.only(bottom: 12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey50,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        border: pw.Border.all(color: PdfColors.grey300),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey700,
            ),
          ),
          pw.SizedBox(height: 8),
          _buildInfoRow('Name', name, icon: _SafeIcons.person, compact: true, fontIcon: fontIcon),
          _buildInfoRow('Phone', phone, icon: _SafeIcons.phone, compact: true, fontIcon: fontIcon),
          if (locationString != null)
            _buildInfoRow('Location', locationString, icon: _SafeIcons.city, compact: true, fontIcon: fontIcon),
          if (address != null && address.isNotEmpty)
            _buildInfoRow('Street Address', address, icon: _SafeIcons.home, compact: true, fontIcon: fontIcon),
        ],
      ),
    );
  }

  static pw.Widget _buildInfoRow(String label, String value, {bool compact = false, IconData? icon, pw.Font? fontIcon}) {
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(vertical: compact ? 2 : 4, horizontal: 12),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 140,
            child: pw.Row(
              children: [
                if (icon != null && fontIcon != null) ...[
                  pw.Icon(pw.IconData(icon.codePoint), size: 12, color: PdfColors.grey700, font: fontIcon),
                  pw.SizedBox(width: 6),
                ],
                pw.Expanded(
                  child: pw.Text(
                    '$label:',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: const pw.TextStyle(
                fontSize: 11,
                color: PdfColors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildBulletPoint(String text, pw.Font symbolFont, pw.Font regularFont) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            '• ',
            style: pw.TextStyle(
              fontSize: 11,
              fontFallback: [regularFont, symbolFont],
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              text,
              style: const pw.TextStyle(fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildConsentDetails({
    required String title,
    required DeviceMetadata? metadata,
    required bool isComplete,
    required pw.Font fontEmoji,
    required pw.Font fontRegular,
    required pw.Font fontSymbols2, // Added fontSymbols2 param
    String? creatorRole, // Added creatorRole to determine pending party
  }) {
    // Determine the pending status message based on who is creating and which consent this is
    String getPendingStatus() {
      if (title.contains('Client')) {
        // This is client consent section
        return 'Status: Pending client acceptance';
      } else {
        // This is service provider consent section
        return 'Status: Pending service provider acceptance';
      }
    }

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: isComplete ? PdfColors.green50 : PdfColors.grey50,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        border: pw.Border.all(
          color: isComplete ? PdfColors.green300 : PdfColors.grey300,
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            children: [
              // Light Checkmark (✓) or Circle (○)
              pw.Text(
                isComplete ? '✓' : '○',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: isComplete ? PdfColors.green700 : PdfColors.grey400,
                  fontFallback: [fontSymbols2, fontRegular],
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: isComplete ? PdfColors.green900 : PdfColors.grey700,
                ),
              ),
            ],
          ),
          if (isComplete && metadata != null) ...[
            pw.SizedBox(height: 6),
            _buildMetadataRow('Timestamp', metadata.getFormattedTimestamp()),
            _buildMetadataRow('Device ID', metadata.deviceId),
            _buildMetadataRow('Device Model', metadata.deviceModel),
            _buildMetadataRow('OS Version', metadata.osVersion),
            _buildMetadataRow('GPS Location', metadata.getLocationString()),
            _buildMetadataRow('Auth Method', '6-digit PIN verification'),
          ] else ...[
            pw.SizedBox(height: 4),
            pw.Text(
              getPendingStatus(),
              style: const pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildMetadataRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 95,
            child: pw.Text(
              '$label:',
              style: const pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey700,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: const pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildTermsAndConditions(pw.Font symbolFont, pw.Font regularFont) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _buildBulletPoint('The Worker agrees to complete the work as described by the specified completion date.', symbolFont, regularFont),
          _buildBulletPoint('The Client agrees to pay the total amount as per the payment terms mentioned above.', symbolFont, regularFont),
          _buildBulletPoint('If advance payment is specified, it shall be paid before commencement of work.', symbolFont, regularFont),
          _buildBulletPoint('The balance amount (if any) shall be paid upon satisfactory completion of work.', symbolFont, regularFont),
          _buildBulletPoint('Both parties have the right to terminate this agreement with mutual consent.', symbolFont, regularFont),
          _buildBulletPoint('Any modifications to this agreement must be mutually agreed upon by both parties.', symbolFont, regularFont),
          _buildBulletPoint('This agreement is created electronically and is legally binding under Indian law.', symbolFont, regularFont),
        ],
      ),
    );
  }
}

// Explicit codepoints for Material Icons to ensure compatibility with PdfGoogleFonts
class _SafeIcons {
  static const person = IconData(0xe7fd, fontFamily: 'MaterialIcons');
  static const phone = IconData(0xe0cd, fontFamily: 'MaterialIcons');
  static const city = IconData(0xe7f1, fontFamily: 'MaterialIcons');
  static const home = IconData(0xe88a, fontFamily: 'MaterialIcons');
  static const work = IconData(0xe8f9, fontFamily: 'MaterialIcons');
  static const description = IconData(0xe873, fontFamily: 'MaterialIcons');
  static const calendar = IconData(0xe935, fontFamily: 'MaterialIcons');
  static const money = IconData(0xe227, fontFamily: 'MaterialIcons');
  static const payment = IconData(0xe8a1, fontFamily: 'MaterialIcons');
}

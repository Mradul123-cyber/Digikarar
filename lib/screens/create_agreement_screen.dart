import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'dart:math';
import 'dart:io';

class CreateAgreementScreen extends StatefulWidget {
  const CreateAgreementScreen({super.key});

  @override
  State<CreateAgreementScreen> createState() => _CreateAgreementScreenState();
}

class _CreateAgreementScreenState extends State<CreateAgreementScreen> {
  final _formKey = GlobalKey<FormState>();
  final _clientPhoneController = TextEditingController();
  final _clientNameController = TextEditingController();
  final _jobDescriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final _advanceAmountController = TextEditingController();

  String _fullPhoneNumber = '';
  DateTime? _selectedDate;
  bool _isLoading = false;

  // Scope of work
  bool _materialsIncluded = false;
  bool _laborOnly = false;
  bool _cleanupIncluded = false;

  // Payment terms
  String _paymentTerms = 'full';

  // Photos
  final List<XFile> _selectedPhotos = [];
  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _clientPhoneController.dispose();
    _clientNameController.dispose();
    _jobDescriptionController.dispose();
    _amountController.dispose();
    _advanceAmountController.dispose();
    super.dispose();
  }

  String _generateCode() {
    final random = Random();
    return (1000 + random.nextInt(9000)).toString();
  }

  String _generateHash(String content) {
    return content.hashCode.toRadixString(16).padLeft(16, '0');
  }

  Future<void> _selectDate() async {
    FocusScope.of(context).unfocus();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF2563EB),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
    FocusScope.of(context).unfocus();
  }

  Future<void> _pickPhotos() async {
    try {
      final List<XFile> images = await _picker.pickMultiImage(
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (images.isNotEmpty && images.length + _selectedPhotos.length <= 5) {
        setState(() {
          _selectedPhotos.addAll(images);
        });
      } else if (images.length + _selectedPhotos.length > 5) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Maximum 5 photos allowed')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking photos: $e')),
      );
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _selectedPhotos.removeAt(index);
    });
  }

  Future<void> _createAgreement() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select completion date')),
      );
      return;
    }

    if (_paymentTerms == 'advance' &&
        (_advanceAmountController.text.isEmpty ||
            int.tryParse(_advanceAmountController.text) == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter advance amount')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final code = _generateCode();
      final agreementId = 'DH-$code';

      List<String> scope = [];
      if (_materialsIncluded) scope.add('Materials included');
      if (_laborOnly) scope.add('Labor only');
      if (_cleanupIncluded) scope.add('Cleanup included');

      final agreementContent = '''
Worker: Demo Worker
Client: ${_clientNameController.text}
Phone: $_fullPhoneNumber
Job: ${_jobDescriptionController.text}
Amount: ₹${_amountController.text}
Date: ${_selectedDate!.toIso8601String()}
Scope: ${scope.join(', ')}
''';

      final agreementHash = _generateHash(agreementContent);

      final agreementData = {
        'agreementId': agreementId,
        'code': code,
        'status': 'pending',
        'worker': {
          'id': 'demo_worker_001',
          'name': 'Demo Worker',
          'phone': '+91-9876543210',
          'profession': 'Plumber',
        },
        'client': {
          'name': _clientNameController.text,
          'phone': _fullPhoneNumber,
        },
        'jobDescription': _jobDescriptionController.text,
        'amount': int.parse(_amountController.text),
        'paymentMode': 'cash',
        'paymentTerms': _paymentTerms,
        'advanceAmount': _paymentTerms == 'advance'
            ? int.parse(_advanceAmountController.text)
            : 0,
        'completionDate': Timestamp.fromDate(_selectedDate!),
        'scope': scope,
        'createdAt': FieldValue.serverTimestamp(),
        'confirmedAt': null,
        'completedAt': null,
        'beforePhotos': [],
        'afterPhotos': [],
        'legalProof': {
          'agreementHash': agreementHash,
          'systemInfo': {
            'appVersion': '1.0.0',
            'platform': 'Android',
            'createdBy': 'DigiKarar App',
            'certificateFormat': 'BSA_2023_Section_63',
          },
        },
        'certificateUrl': null,
      };

      await FirebaseFirestore.instance
          .collection('agreements')
          .doc(agreementId)
          .set(agreementData);

      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        _showSuccessDialog(code, agreementId);
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  void _showSuccessDialog(String code, String agreementId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Row(
          children: [
            Icon(LucideIcons.checkCircle2, color: Colors.green, size: 28),
            SizedBox(width: 8),
            Text('Agreement Created!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Share this code with your client:',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  code,
                  style: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 8,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Agreement ID: $agreementId',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _clientPhoneController.clear();
              _clientNameController.clear();
              _jobDescriptionController.clear();
              _amountController.clear();
              _advanceAmountController.clear();
              setState(() {
                _fullPhoneNumber = '';
                _selectedDate = null;
                _selectedPhotos.clear();
                _materialsIncluded = false;
                _laborOnly = false;
                _cleanupIncluded = false;
                _paymentTerms = 'full';
              });
            },
            child: const Text('Create Another'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
            ),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: const Color(0xFF2563EB),
        elevation: 0,
        toolbarHeight: 80,
        title: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(LucideIcons.fileText, color: Colors.white, size: 24),
                const SizedBox(width: 8),
                const Text(
                  'DigiKarar',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Legal proof in 60 seconds',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
              ),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: GestureDetector(
          onTap: () {
            FocusScope.of(context).unfocus();
          },
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                      // Client Details
                      _buildSectionTitle(LucideIcons.user, 'Client Details'),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: _clientNameController,
                        label: 'Client Name',
                        hint: 'Mradul',
                        validator: (value) =>
                            value?.isEmpty ?? true ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Phone Number',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          IntlPhoneField(
                            controller: _clientPhoneController,
                            decoration: InputDecoration(
                              hintText: '9999999999',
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
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.red),
                              ),
                              focusedErrorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.red, width: 2),
                              ),
                              filled: true,
                              fillColor: Colors.grey[50],
                              counterText: '',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            ),
                            initialCountryCode: 'IN',
                            onChanged: (phone) {
                              setState(() {
                                _fullPhoneNumber = phone.completeNumber;
                              });
                            },
                            validator: (phone) {
                              if (phone == null || phone.number.isEmpty) {
                                return 'Required';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Job Details
                      _buildSectionTitle(LucideIcons.briefcase, 'Job Details'),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: _jobDescriptionController,
                        label: 'Job Description',
                        hint: 'Fix bathroom tap',
                        maxLines: 3,
                        validator: (value) =>
                            value?.isEmpty ?? true ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Expected Completion Date',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: _selectDate,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 14),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                border: Border.all(color: Colors.grey[300]!),
                                borderRadius: BorderRadius.circular(12),
                              ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.grey[100],
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Icon(LucideIcons.calendar,
                                    size: 18, color: Colors.grey[700]),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                _selectedDate == null
                                    ? 'December 18th, 2025'
                                    : DateFormat('MMMM dd, yyyy')
                                        .format(_selectedDate!),
                                style: TextStyle(
                                  color: _selectedDate == null
                                      ? Colors.grey[600]
                                      : Colors.black,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Scope of Work
                      _buildSectionTitle(LucideIcons.fileText, 'Scope of Work'),
                      const SizedBox(height: 8),
                      _buildCheckboxOption(
                        'Materials Included',
                        _materialsIncluded,
                        (value) => setState(() => _materialsIncluded = value),
                      ),
                      _buildCheckboxOption(
                        'Labor Only',
                        _laborOnly,
                        (value) => setState(() => _laborOnly = value),
                      ),
                      _buildCheckboxOption(
                        'Cleanup Included',
                        _cleanupIncluded,
                        (value) => setState(() => _cleanupIncluded = value),
                      ),
                      const SizedBox(height: 24),

                      // Payment Details
                      _buildSectionTitle(
                          LucideIcons.indianRupee, 'Payment Details'),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: _amountController,
                        label: 'Total Amount',
                        hint: '9000',
                        prefix: '₹ ',
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value?.isEmpty ?? true) return 'Required';
                          if (int.tryParse(value!) == null)
                            return 'Enter valid amount';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Payment Type',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildRadioOption(
                        'Full Payment on Completion',
                        'full',
                        _paymentTerms,
                        (value) => setState(() => _paymentTerms = value),
                      ),
                      _buildRadioOption(
                        'Advance + Balance',
                        'advance',
                        _paymentTerms,
                        (value) => setState(() => _paymentTerms = value),
                      ),
                      if (_paymentTerms == 'advance') ...[
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: _advanceAmountController,
                          label: 'Advance Amount',
                          hint: '4999',
                          prefix: '₹ ',
                          keyboardType: TextInputType.number,
                        ),
                      ],
                      const SizedBox(height: 24),

                      // Photos
                      _buildSectionTitle(LucideIcons.camera, 'Photos (Optional)'),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _pickPhotos,
                        child: Container(
                          height: 120,
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            border: Border.all(
                              color: Colors.grey[300]!,
                              style: BorderStyle.solid,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(LucideIcons.imagePlus,
                                    size: 40, color: Colors.grey[400]),
                                const SizedBox(height: 8),
                                Text(
                                  'Add Photos (Max 5)',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_selectedPhotos.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 80,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _selectedPhotos.length,
                            itemBuilder: (context, index) {
                              return Stack(
                                children: [
                                  Container(
                                    width: 80,
                                    margin: const EdgeInsets.only(right: 8),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      image: DecorationImage(
                                        image: FileImage(
                                            File(_selectedPhotos[index].path)),
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 2,
                                    right: 10,
                                    child: InkWell(
                                      onTap: () => _removePhoto(index),
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: const BoxDecoration(
                                          color: Colors.red,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          LucideIcons.x,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 32),

                      // Create Button
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          onPressed: _createAgreement,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.verified, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Create Agreement',
                                style: TextStyle(fontSize: 16),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF2563EB)),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2563EB),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    String? prefix,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            prefixText: prefix,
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
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.red),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.red, width: 2),
            ),
            filled: true,
            fillColor: Colors.grey[50],
            counterText: '',
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
          maxLines: maxLines,
          maxLength: maxLength,
          keyboardType: keyboardType,
          validator: validator,
        ),
      ],
    );
  }

  Widget _buildCheckboxOption(String label, bool value, Function(bool) onChanged) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? const Color(0xFF2563EB) : Colors.transparent,
                border: Border.all(
                  color: value ? Colors.black : const Color(0xFF2563EB),
                  width: value ? 2 : 2,
                ),
              ),
              child: value
                  ? const Icon(
                      LucideIcons.check,
                      color: Colors.white,
                      size: 16,
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRadioOption(String label, String value, String groupValue, Function(String) onChanged) {
    final isSelected = value == groupValue;
    return InkWell(
      onTap: () => onChanged(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF2563EB),
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

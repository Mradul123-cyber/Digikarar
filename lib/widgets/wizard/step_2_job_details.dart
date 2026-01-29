import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../models/agreement_wizard_data.dart';
import '../../utils/text_validators.dart';
import 'chat_question.dart';

class Step2JobDetails extends StatefulWidget {
  final AgreementWizardData wizardData;
  final TextEditingController descriptionController;
  final VoidCallback onUpdate;

  const Step2JobDetails({
    super.key,
    required this.wizardData,
    required this.descriptionController,
    required this.onUpdate,
  });

  @override
  State<Step2JobDetails> createState() => _Step2JobDetailsState();
}

class _Step2JobDetailsState extends State<Step2JobDetails> {
  String? _titleError;
  String? _descriptionError;
  String? _selectedDuration; // Track which duration was selected

  Future<void> _selectDate(BuildContext context) async {
    // Dismiss keyboard before showing date picker
    FocusScope.of(context).unfocus();
    
    // Add a small delay to ensure keyboard is dismissed
    await Future.delayed(const Duration(milliseconds: 100));
    
    if (!context.mounted) return;
    
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)), // 5 years for long projects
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
    
    if (picked != null && mounted) {
      setState(() {
        widget.wizardData.completionDate = picked;
        _selectedDuration = 'custom_date'; // Mark as custom date
        widget.wizardData.hasDurationSelected = true; // Mark as selected
      });
      widget.onUpdate();
      
      // Ensure keyboard stays dismissed after date selection
      // Use a transparent focus node to prevent text field from getting focus
      FocusScope.of(context).requestFocus(FocusNode());
      
      // Add delay and unfocus again to be absolutely sure
      await Future.delayed(const Duration(milliseconds: 100));
      if (mounted) {
        FocusScope.of(context).unfocus();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Dismiss keyboard when tapping outside
        FocusScope.of(context).unfocus();
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          const ChatQuestion(
            question: "What's the job?",
            subtitle: "Describe what work needs to be done",
            icon: LucideIcons.briefcase,
          ),
          const SizedBox(height: 32),

          // Agreement Title (Optional)
          const Text(
            'Agreement Title (Optional)',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Give this agreement a memorable name',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: widget.wizardData.agreementTitle,
            maxLength: 50,
            decoration: InputDecoration(
              hintText: 'e.g., House Painting - Dec 2024',
              errorText: _titleError,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.red),
              ),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            onChanged: (value) {
              // Validate for emojis
              if (TextValidators.containsEmoji(value)) {
                setState(() {
                  _titleError = 'Emojis are not allowed in legal documents';
                });
                widget.wizardData.hasTitleError = true;
              } else {
                setState(() {
                  _titleError = null;
                });
                widget.wizardData.hasTitleError = false;
              }
              widget.wizardData.agreementTitle = value;
              widget.onUpdate();
            },
          ),
          const SizedBox(height: 20),

          // Job Description
          const Text(
            'Job Description',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: widget.descriptionController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'e.g., Fix bathroom tap, install new lights...',
              errorText: _descriptionError,
              errorMaxLines: 2,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.red),
              ),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            onChanged: (value) {
              // Validate for emojis
              if (TextValidators.containsEmoji(value)) {
                setState(() {
                  _descriptionError = 'Emojis are not allowed in legal documents';
                });
                widget.wizardData.hasDescriptionError = true;
              } else {
                setState(() {
                  _descriptionError = null;
                });
                widget.wizardData.hasDescriptionError = false;
              }
              widget.wizardData.jobDescription = value;
              widget.onUpdate();
            },
          ),
          const SizedBox(height: 20),

          // Expected Duration (instead of specific date)
          const Text(
            'Expected Duration for Completion *',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              border: Border.all(color: const Color(0xFFE5E7EB)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: _getSelectedDuration(),
                hint: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Select expected duration...'),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                borderRadius: BorderRadius.circular(12),
                items: const [
                  DropdownMenuItem(
                    value: 'within_1_week',
                    child: Text('Within 1 week'),
                  ),
                  DropdownMenuItem(
                    value: 'within_2_weeks',
                    child: Text('Within 2 weeks'),
                  ),
                  DropdownMenuItem(
                    value: 'within_1_month',
                    child: Text('Within 1 month'),
                  ),
                  DropdownMenuItem(
                    value: 'approx_2_months',
                    child: Text('Approximately 2 months'),
                  ),
                  DropdownMenuItem(
                    value: 'approx_3_months',
                    child: Text('Approximately 3 months'),
                  ),
                  DropdownMenuItem(
                    value: 'approx_6_months',
                    child: Text('Approximately 6 months'),
                  ),
                  DropdownMenuItem(
                    value: 'approx_1_year',
                    child: Text('Approximately 1 year'),
                  ),
                  DropdownMenuItem(
                    value: 'custom_date',
                    child: Text('📅 Choose specific date'),
                  ),
                  DropdownMenuItem(
                    value: 'reasonable_time',
                    child: Text('Within reasonable time'),
                  ),
                ],
                onChanged: (value) async {
                  if (value == null) return;
                  
                  if (value == 'custom_date') {
                    // Open date picker
                    await _selectDate(context);
                  } else {
                    setState(() {
                      _selectedDuration = value; // Store selected duration
                      widget.wizardData.hasDurationSelected = true; // Mark as selected
                      final now = DateTime.now();
                      switch (value) {
                        case 'within_1_week':
                          widget.wizardData.completionDate = now.add(const Duration(days: 7));
                          break;
                        case 'within_2_weeks':
                          widget.wizardData.completionDate = now.add(const Duration(days: 14));
                          break;
                        case 'within_1_month':
                          widget.wizardData.completionDate = DateTime(now.year, now.month + 1, now.day);
                          break;
                        case 'approx_2_months':
                          widget.wizardData.completionDate = DateTime(now.year, now.month + 2, now.day);
                          break;
                        case 'approx_3_months':
                          widget.wizardData.completionDate = DateTime(now.year, now.month + 3, now.day);
                          break;
                        case 'approx_6_months':
                          widget.wizardData.completionDate = DateTime(now.year, now.month + 6, now.day);
                          break;
                        case 'approx_1_year':
                          widget.wizardData.completionDate = DateTime(now.year + 1, now.month, now.day);
                          break;
                        case 'reasonable_time':
                          widget.wizardData.completionDate = null;
                          break;
                      }
                    });
                    widget.onUpdate();
                  }
                },
              ),
            ),
          ),
          if (widget.wizardData.completionDate != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.calendar, size: 14, color: Colors.blue.shade700),
                  const SizedBox(width: 6),
                  Text(
                    'Target: ${DateFormat('MMMM dd, yyyy').format(widget.wizardData.completionDate!)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.blue.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_getSelectedDuration() == 'reasonable_time') ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.info, size: 14, color: Colors.amber.shade700),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Work will be completed as agreed between both parties',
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
        ],
      ),
      ),
    );
  }

  String? _getSelectedDuration() {
    // Return stored selection
    return _selectedDuration;
  }
}

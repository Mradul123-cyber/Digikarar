import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import '../../models/agreement_wizard_data.dart';
import '../../utils/text_validators.dart';
import 'chat_question.dart';
import 'quick_select_chips.dart';

class Step4PaymentDetails extends StatefulWidget {
  final AgreementWizardData wizardData;
  final TextEditingController amountController;
  final TextEditingController advanceAmountController;
  final VoidCallback onUpdate;

  const Step4PaymentDetails({
    super.key,
    required this.wizardData,
    required this.amountController,
    required this.advanceAmountController,
    required this.onUpdate,
  });

  @override
  State<Step4PaymentDetails> createState() => _Step4PaymentDetailsState();
}

class _Step4PaymentDetailsState extends State<Step4PaymentDetails> {
  final List<ChipOption> _paymentOptions = const [
    ChipOption(
      value: 'full',
      label: 'Full Payment',
      icon: LucideIcons.wallet,
      description: 'Pay entire amount at completion',
    ),
    ChipOption(
      value: 'advance',
      label: 'Advance + Balance',
      icon: LucideIcons.creditCard,
      description: 'Part now, rest on completion',
    ),
    ChipOption(
      value: 'custom',
      label: 'Custom Plan',
      icon: LucideIcons.calendar,
      description: 'Multiple payment milestones',
    ),
  ];

  void _selectPaymentType(String value) {
    setState(() {
      widget.wizardData.paymentType = value;
      if (value == 'full') {
        widget.wizardData.advanceAmount = null;
        widget.advanceAmountController.clear();
        widget.wizardData.paymentMilestones.clear();
      } else if (value == 'custom') {
        widget.wizardData.advanceAmount = null;
        widget.advanceAmountController.clear();
      } else if (value == 'advance') {
        widget.wizardData.paymentMilestones.clear();
      }
    });
    widget.onUpdate();
  }

  void _addMilestone() async {
    if (widget.wizardData.totalAmount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter total amount first')),
      );
      return;
    }

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _AddMilestoneDialog(
        totalAmount: widget.wizardData.totalAmount!,
        existingMilestones: widget.wizardData.paymentMilestones,
      ),
    );

    if (result != null) {
      setState(() {
        widget.wizardData.paymentMilestones.add(PaymentMilestone(
          id: 'milestone_${DateTime.now().millisecondsSinceEpoch}',
          name: result['name'],
          amount: result['amount'],
          expectedDate: result['date'],
          description: result['description'] ?? '',
          order: widget.wizardData.paymentMilestones.length + 1,
        ));
        
        // Auto-sort milestones by date (chronological order)
        widget.wizardData.paymentMilestones.sort((a, b) => a.expectedDate.compareTo(b.expectedDate));
        
        // Update order numbers and auto-rename if needed
        const autoNames = [
          'First Payment',
          'Second Payment',
          'Third Payment',
          'Fourth Payment',
          'Fifth Payment',
          'Sixth Payment',
          'Seventh Payment',
          'Eighth Payment',
          'Ninth Payment',
          'Tenth Payment',
        ];
        
        for (int i = 0; i < widget.wizardData.paymentMilestones.length; i++) {
          final milestone = widget.wizardData.paymentMilestones[i];
          milestone.order = i + 1;
          
          // Smart rename: Only rename if current name is an auto-generated one
          final isAutoName = autoNames.contains(milestone.name) || 
                             milestone.name.startsWith('Payment ');
          
          if (isAutoName && i < autoNames.length) {
            milestone.name = autoNames[i];
          } else if (isAutoName) {
            milestone.name = 'Payment ${i + 1}';
          }
          // If custom name, keep it as is
        }
      });
      widget.onUpdate();
    }
  }

  void _editMilestone(int index) async {
    final milestone = widget.wizardData.paymentMilestones[index];
    
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _AddMilestoneDialog(
        totalAmount: widget.wizardData.totalAmount!,
        existingMilestones: widget.wizardData.paymentMilestones,
        editingMilestone: milestone,
        editingIndex: index,
      ),
    );

    if (result != null) {
      setState(() {
        widget.wizardData.paymentMilestones[index] = PaymentMilestone(
          id: milestone.id,
          name: result['name'],
          amount: result['amount'],
          expectedDate: result['date'],
          description: result['description'] ?? '',
          order: milestone.order,
        );
        
        // Auto-sort milestones by date (chronological order)
        widget.wizardData.paymentMilestones.sort((a, b) => a.expectedDate.compareTo(b.expectedDate));
        
        // Update order numbers and auto-rename if needed
        const autoNames = [
          'First Payment',
          'Second Payment',
          'Third Payment',
          'Fourth Payment',
          'Fifth Payment',
          'Sixth Payment',
          'Seventh Payment',
          'Eighth Payment',
          'Ninth Payment',
          'Tenth Payment',
        ];
        
        for (int i = 0; i < widget.wizardData.paymentMilestones.length; i++) {
          final m = widget.wizardData.paymentMilestones[i];
          m.order = i + 1;
          
          // Smart rename: Only rename if current name is an auto-generated one
          final isAutoName = autoNames.contains(m.name) || 
                             m.name.startsWith('Payment ');
          
          if (isAutoName && i < autoNames.length) {
            m.name = autoNames[i];
          } else if (isAutoName) {
            m.name = 'Payment ${i + 1}';
          }
          // If custom name, keep it as is
        }
      });
      widget.onUpdate();
    }
  }

  void _deleteMilestone(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(LucideIcons.alertTriangle, color: Colors.orange, size: 24),
            SizedBox(width: 12),
            Text('Delete Milestone?'),
          ],
        ),
        content: Text(
          'Are you sure you want to delete this milestone?',
          style: TextStyle(fontSize: 14, color: Colors.grey[700]),
        ),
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        widget.wizardData.paymentMilestones.removeAt(index);
        // Reorder remaining milestones
        for (int i = 0; i < widget.wizardData.paymentMilestones.length; i++) {
          widget.wizardData.paymentMilestones[i].order = i + 1;
        }
      });
      widget.onUpdate();
    }
  }

  int get _plannedAmount {
    if (widget.wizardData.paymentMilestones.isEmpty) return 0;
    return widget.wizardData.paymentMilestones.fold<int>(0, (sum, m) => sum + m.amount);
  }

  int get _remainingAmount {
    final total = widget.wizardData.totalAmount ?? 0;
    return total - _plannedAmount;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ChatQuestion(
              question: "What's the payment plan?",
              subtitle: "How will the client pay for this work?",
              icon: LucideIcons.indianRupee,
            ),
            const SizedBox(height: 32),

            // Total Amount
            const Text(
              'Total Amount',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: widget.amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: 'Enter total amount',
                prefixText: '₹ ',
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
                filled: true,
                fillColor: const Color(0xFFF9FAFB),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              onChanged: (value) {
                widget.wizardData.totalAmount = int.tryParse(value);
                widget.onUpdate();
              },
            ),
            const SizedBox(height: 24),

            // Payment Type
            const Text(
              'Payment Structure',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            QuickSelectChips(
              options: _paymentOptions,
              selectedValue: widget.wizardData.paymentType,
              onToggle: _selectPaymentType,
              multiSelect: false,
              cardStyle: true,
            ),

            // Full Payment (Default - no extra fields)
            if (widget.wizardData.paymentType == 'full') ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.checkCircle, size: 18, color: Colors.green.shade700),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Payment due at completion',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.green.shade900,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Advance Payment
            if (widget.wizardData.paymentType == 'advance') ...[
              const SizedBox(height: 20),
              const Text(
                'Advance Amount',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: widget.advanceAmountController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: 'Enter advance amount',
                  prefixText: '₹ ',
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
                  filled: true,
                  fillColor: const Color(0xFFF9FAFB),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                onChanged: (value) {
                  widget.wizardData.advanceAmount = int.tryParse(value);
                  widget.onUpdate();
                },
              ),
              if (widget.wizardData.totalAmount != null &&
                  widget.wizardData.advanceAmount != null) ...[
                const SizedBox(height: 8),
                if (widget.wizardData.advanceAmount! >= widget.wizardData.totalAmount!)
                  const Text(
                    '⚠️ Advance must be less than total amount',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.red,
                      fontWeight: FontWeight.w500,
                    ),
                  )
                else
                  Text(
                    'Balance: ₹${widget.wizardData.totalAmount! - widget.wizardData.advanceAmount!}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF6B7280),
                    ),
                  ),
              ],
            ],

            // Custom Payment Plan
            if (widget.wizardData.paymentType == 'custom') ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  const Text(
                    'Payment Milestones',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.black87,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Total: ₹${widget.wizardData.totalAmount ?? 0}',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Milestones List
              if (widget.wizardData.paymentMilestones.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(LucideIcons.calendar, size: 32, color: Colors.grey.shade400),
                        const SizedBox(height: 8),
                        Text(
                          'No milestones yet',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...widget.wizardData.paymentMilestones.asMap().entries.map((entry) {
                  final index = entry.key;
                  final milestone = entry.value;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2563EB).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                milestone.name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(LucideIcons.edit2, size: 16),
                              onPressed: () => _editMilestone(index),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(LucideIcons.trash2, size: 16, color: Colors.red),
                              onPressed: () => _deleteMilestone(index),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(LucideIcons.indianRupee, size: 14, color: Colors.grey[600]),
                            const SizedBox(width: 4),
                            Text(
                              '₹${milestone.amount}',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[700],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Icon(LucideIcons.calendar, size: 14, color: Colors.grey[600]),
                            const SizedBox(width: 4),
                            Text(
                              DateFormat('MMM dd, yyyy').format(milestone.expectedDate),
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                        if (milestone.description.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            milestone.description,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList(),
              
              const SizedBox(height: 12),
              
              // Add Milestone Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _addMilestone,
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('Add Milestone'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: Color(0xFF2563EB)),
                    foregroundColor: const Color(0xFF2563EB),
                  ),
                ),
              ),
              
              const SizedBox(height: 12),
              
              // Summary
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _remainingAmount == 0 ? Colors.green.shade50 : Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _remainingAmount == 0 ? Colors.green.shade200 : Colors.orange.shade200,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Planned:',
                          style: TextStyle(fontSize: 13),
                        ),
                        Text(
                          '₹$_plannedAmount',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Remaining:',
                          style: TextStyle(fontSize: 13),
                        ),
                        Text(
                          '₹$_remainingAmount',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _remainingAmount == 0 ? Colors.green : Colors.orange,
                          ),
                        ),
                      ],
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
}

// Add Milestone Dialog
class _AddMilestoneDialog extends StatefulWidget {
  final int totalAmount;
  final List<PaymentMilestone> existingMilestones;
  final PaymentMilestone? editingMilestone;
  final int? editingIndex;

  const _AddMilestoneDialog({
    required this.totalAmount,
    required this.existingMilestones,
    this.editingMilestone,
    this.editingIndex,
  });

  @override
  State<_AddMilestoneDialog> createState() => _AddMilestoneDialogState();
}

class _AddMilestoneDialogState extends State<_AddMilestoneDialog> {
  late TextEditingController _nameController;
  late TextEditingController _amountController;
  late TextEditingController _descriptionController;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    // Auto-generate name if creating new milestone
    final autoName = widget.editingMilestone?.name ?? _getAutoGeneratedName();
    _nameController = TextEditingController(text: autoName);
    _amountController = TextEditingController(
      text: widget.editingMilestone?.amount.toString() ?? '',
    );
    _descriptionController = TextEditingController(
      text: widget.editingMilestone?.description ?? '',
    );
    _selectedDate = widget.editingMilestone?.expectedDate ?? DateTime.now();
  }

  // Auto-generate milestone name based on order
  String _getAutoGeneratedName() {
    final count = widget.existingMilestones.length + 1;
    const names = [
      'First Payment',
      'Second Payment',
      'Third Payment',
      'Fourth Payment',
      'Fifth Payment',
      'Sixth Payment',
      'Seventh Payment',
      'Eighth Payment',
      'Ninth Payment',
      'Tenth Payment',
    ];
    
    if (count <= names.length) {
      return names[count - 1];
    }
    return 'Payment ${count}';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  int get _allocatedAmount {
    int sum = 0;
    for (int i = 0; i < widget.existingMilestones.length; i++) {
      if (widget.editingIndex == null || i != widget.editingIndex) {
        sum += widget.existingMilestones[i].amount;
      }
    }
    return sum;
  }

  int get _remainingAmount => widget.totalAmount - _allocatedAmount;

  // Check how many milestones already use this date
  int _countMilestonesOnDate(DateTime date) {
    int count = 0;
    for (int i = 0; i < widget.existingMilestones.length; i++) {
      // Skip if we're editing this milestone
      if (widget.editingIndex != null && i == widget.editingIndex) continue;
      
      final milestoneDate = widget.existingMilestones[i].expectedDate;
      if (milestoneDate.year == date.year &&
          milestoneDate.month == date.month &&
          milestoneDate.day == date.day) {
        count++;
      }
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(widget.editingMilestone == null ? 'Add Milestone' : 'Edit Milestone'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Milestone Name (Optional)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                hintText: 'Auto-generated (or customize)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.all(12),
                suffixIcon: Icon(LucideIcons.sparkles, size: 16, color: Colors.grey[400]),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Amount', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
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
            if (_remainingAmount >= 0) ...[
              const SizedBox(height: 4),
              Text(
                'Available: ₹$_remainingAmount',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
            const SizedBox(height: 12),
            const Text('Expected Date', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            InkWell(
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate ?? DateTime.now(),
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (date != null) {
                  // Check if date is already used by 2 milestones
                  final usageCount = _countMilestonesOnDate(date);
                  if (usageCount >= 2) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'This date already has 2 milestones. Please select a different date.',
                          ),
                          backgroundColor: Colors.orange,
                        ),
                      );
                    }
                    return;
                  }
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
                    Text(
                      _selectedDate != null
                          ? DateFormat('MMM dd, yyyy').format(_selectedDate!)
                          : 'Select date',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Description (Optional)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            TextField(
              controller: _descriptionController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'e.g., Initial advance payment',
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
            // Name is now auto-generated, so no validation needed
            final name = _nameController.text.trim().isEmpty 
                ? _getAutoGeneratedName() 
                : _nameController.text.trim();
            
            // Validate name for emojis
            if (name.isNotEmpty && TextValidators.containsEmoji(name)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Milestone names cannot contain emojis'),
                  backgroundColor: Colors.red,
                ),
              );
              return;
            }
            
            // Validate description for emojis
            final description = _descriptionController.text.trim();
            if (description.isNotEmpty && TextValidators.containsEmoji(description)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Descriptions cannot contain emojis'),
                  backgroundColor: Colors.red,
                ),
              );
              return;
            }
            
            final amount = int.tryParse(_amountController.text);
            if (amount == null || amount <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Please enter valid amount')),
              );
              return;
            }
            
            if (amount > _remainingAmount) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Amount exceeds remaining ₹$_remainingAmount')),
              );
              return;
            }
            
            if (_selectedDate == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Please select expected date')),
              );
              return;
            }
            
            // Final date validation before saving
            final usageCount = _countMilestonesOnDate(_selectedDate!);
            if (usageCount >= 2) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('This date already has 2 milestones'),
                  backgroundColor: Colors.orange,
                ),
              );
              return;
            }
            
            Navigator.pop(context, {
              'name': name, // Use the name variable from above
              'amount': amount,
              'date': _selectedDate!,
              'description': _descriptionController.text.trim(),
            });
          },
          child: Text(widget.editingMilestone == null ? 'Add' : 'Update'),
        ),
      ],
    );
  }
}

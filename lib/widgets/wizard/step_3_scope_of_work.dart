import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../models/agreement_wizard_data.dart';
import '../../data/scope_categories.dart';
import '../../utils/text_validators.dart';
import 'chat_question.dart';

class Step3ScopeOfWork extends StatefulWidget {
  final AgreementWizardData wizardData;
  final VoidCallback onUpdate;

  const Step3ScopeOfWork({
    super.key,
    required this.wizardData,
    required this.onUpdate,
  });

  @override
  State<Step3ScopeOfWork> createState() => _Step3ScopeOfWorkState();
}

class _Step3ScopeOfWorkState extends State<Step3ScopeOfWork> {
  final TextEditingController _customScopeController = TextEditingController();

  @override
  void dispose() {
    _customScopeController.dispose();
    super.dispose();
  }

  void _addScopeItem(ScopeTemplate template) {
    final scopeItem = ScopeItem(
      templateId: template.id,
      text: template.getText(template.defaultQty),
      quantity: template.defaultQty,
      unit: template.unit,
    );

    setState(() {
      widget.wizardData.scopeItems.add(scopeItem);
    });
    widget.onUpdate();
  }

  void _removeScopeItem(int index) {
    setState(() {
      widget.wizardData.scopeItems.removeAt(index);
    });
    widget.onUpdate();
  }

  void _editScopeItem(int index) async {
    final item = widget.wizardData.scopeItems[index];
    
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _EditScopeDialog(
        initialText: item.text,
        initialQuantity: item.quantity,
        unit: item.unit,
        templateId: item.templateId,
      ),
    );

    if (result != null) {
      setState(() {
        widget.wizardData.scopeItems[index].text = result['text'];
        widget.wizardData.scopeItems[index].quantity = result['quantity'];
      });
      widget.onUpdate();
    }
  }

  void _addCustomScope() {
    final text = _customScopeController.text.trim();
    if (text.isEmpty) return;

    // Validate using TextValidators
    final validationError = TextValidators.validateScopeItem(text);
    if (validationError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(validationError),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      widget.wizardData.customScopeItems.add(text);
      _customScopeController.clear();
    });
    widget.onUpdate();
  }

  void _removeCustomScope(int index) {
    setState(() {
      widget.wizardData.customScopeItems.removeAt(index);
    });
    widget.onUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final selectedCategory = widget.wizardData.selectedCategory != null
        ? ScopeCategories.getById(widget.wizardData.selectedCategory!)
        : null;

    return GestureDetector(
      onTap: () {
        // Dismiss keyboard when tapping outside text fields
        FocusScope.of(context).unfocus();
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ChatQuestion(
            question: "What's the scope of work?",
            subtitle: "Select a category and choose specific tasks",
            icon: LucideIcons.checkSquare,
          ),
          const SizedBox(height: 32),

          // Category Selector
          const Text(
            'Work Category',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE5E7EB)),
              borderRadius: BorderRadius.circular(12),
              color: const Color(0xFFF9FAFB),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: widget.wizardData.selectedCategory,
                hint: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Choose work type...'),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                borderRadius: BorderRadius.circular(12),
                items: ScopeCategories.all.map((category) {
                  return DropdownMenuItem(
                    value: category.id,
                    child: Row(
                      children: [
                        Text(
                          category.icon,
                          style: const TextStyle(fontSize: 18),
                        ),
                        const SizedBox(width: 12),
                        Text(category.name),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    widget.wizardData.selectedCategory = value;
                    // Clear existing template items when category changes
                    widget.wizardData.scopeItems.clear();
                  });
                  widget.onUpdate();
                },
              ),
            ),
          ),

          // Show templates if category is selected
          if (selectedCategory != null) ...[
            const SizedBox(height: 32),
            Text(
              'Quick Options for ${selectedCategory.name}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            
            // Template chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: selectedCategory.templates.map((template) {
                // Check if this template is already selected
                final isSelected = widget.wizardData.scopeItems
                    .any((item) => item.templateId == template.id);

                return FilterChip(
                  label: Text(template.getText(template.defaultQty)),
                  selected: isSelected,
                  onSelected: (selected) {
                    if (selected) {
                      _addScopeItem(template);
                    } else {
                      final index = widget.wizardData.scopeItems
                          .indexWhere((item) => item.templateId == template.id);
                      if (index != -1) {
                        _removeScopeItem(index);
                      }
                    }
                  },
                  selectedColor: Colors.blue.shade100,
                  checkmarkColor: Colors.blue.shade700,
                  side: BorderSide(
                    color: isSelected ? Colors.blue.shade300 : Colors.grey.shade300,
                  ),
                );
              }).toList(),
            ),
          ],

          // Selected scope items (editable)
          if (widget.wizardData.scopeItems.isNotEmpty) ...[
            const SizedBox(height: 32),
            const Text(
              'Selected Tasks',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            ...widget.wizardData.scopeItems.asMap().entries.map((entry) {
              final index = entry.key;
              final item = entry.value;
              
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      LucideIcons.checkSquare,
                      size: 18,
                      color: Colors.green.shade700,
                    ),
                  ),
                  title: Text(
                    item.text,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(LucideIcons.edit, size: 18, color: Colors.grey.shade600),
                        onPressed: () => _editScopeItem(index),
                        tooltip: 'Edit',
                      ),
                      IconButton(
                        icon: Icon(LucideIcons.trash2, size: 18, color: Colors.red.shade400),
                        onPressed: () => _removeScopeItem(index),
                        tooltip: 'Remove',
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ],

          const SizedBox(height: 32),

          // Custom scope input
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade100),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.plus, size: 18, color: Colors.blue.shade700),
                    const SizedBox(width: 8),
                    Text(
                      'Add Custom Task',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue.shade900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _customScopeController,
                  maxLength: 100,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'E.g., Install water purifier with wiring',
                    hintStyle: TextStyle(color: Colors.grey.shade400),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    counterText: '',
                  ),
                  onSubmitted: (_) => _addCustomScope(),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Max 100 characters',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _addCustomScope,
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: const Text('Add'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 32),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Display custom scope items as chips
          if (widget.wizardData.customScopeItems.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'Custom Tasks:',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(
                widget.wizardData.customScopeItems.length,
                (index) {
                  final item = widget.wizardData.customScopeItems[index];
                  return Chip(
                    label: Text(
                      item,
                      style: const TextStyle(fontSize: 13),
                    ),
                    deleteIcon: const Icon(LucideIcons.x, size: 16),
                    onDeleted: () => _removeCustomScope(index),
                    backgroundColor: Colors.blue.shade50,
                    side: BorderSide(color: Colors.blue.shade200),
                    deleteIconColor: Colors.blue.shade700,
                  );
                },
              ),
            ),
          ],
        ],
      ),
      ),
    );
  }
}

// Edit scope dialog
class _EditScopeDialog extends StatefulWidget {
  final String initialText;
  final int initialQuantity;
  final String unit;
  final String templateId;

  const _EditScopeDialog({
    required this.initialText,
    required this.initialQuantity,
    required this.unit,
    required this.templateId,
  });

  @override
  State<_EditScopeDialog> createState() => _EditScopeDialogState();
}

class _EditScopeDialogState extends State<_EditScopeDialog> {
  late int _quantity;
  late TextEditingController _quantityController;
  late TextEditingController _textController;
  bool _isProgrammaticUpdate = false;

  @override
  void initState() {
    super.initState();
    _quantity = widget.initialQuantity;
    _quantityController = TextEditingController(text: _quantity.toString());
    _textController = TextEditingController(text: widget.initialText);
    
    // Listen to quantity changes and auto-update text
    _quantityController.addListener(() {
      final newQty = int.tryParse(_quantityController.text);
      if (newQty != null && newQty != _quantity) {
        setState(() {
          _quantity = newQty;
          // Auto-update text with new quantity
          _isProgrammaticUpdate = true;
          _textController.text = widget.initialText.replaceAllMapped(
            RegExp(r'\d+'),
            (match) => _quantity.toString(),
          );
          _isProgrammaticUpdate = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Edit Task'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Task description (editable)
            const Text(
              'Task Description',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _textController,
              maxLines: 2,
              maxLength: 100,
              decoration: InputDecoration(
                hintText: 'Edit task description',
                helperText: 'Auto-updates when you change quantity below',
                helperMaxLines: 2,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
            
            // Quantity editor (if unit exists)
            if (widget.unit.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text(
                    'Quantity',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      widget.unit,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  // Decrease button
                  IconButton(
                    onPressed: () {
                      if (_quantity > 1) {
                        setState(() {
                          _quantity--;
                          _quantityController.text = _quantity.toString();
                          // Update text description
                          _isProgrammaticUpdate = true;
                          _textController.text = widget.initialText.replaceAllMapped(
                            RegExp(r'\d+'),
                            (match) => _quantity.toString(),
                          );
                          _isProgrammaticUpdate = false;
                        });
                      }
                    },
                    icon: const Icon(LucideIcons.minus, size: 20),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.grey.shade100,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Quantity input
                  Expanded(
                    child: TextField(
                      controller: _quantityController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Increase button
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _quantity++;
                        _quantityController.text = _quantity.toString();
                        // Update text description
                        _isProgrammaticUpdate = true;
                        _textController.text = widget.initialText.replaceAllMapped(
                          RegExp(r'\d+'),
                          (match) => _quantity.toString(),
                        );
                        _isProgrammaticUpdate = false;
                      });
                    },
                    icon: const Icon(LucideIcons.plus, size: 20),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.blue.shade100,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ],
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
            final finalText = _textController.text.trim();

            if (finalText.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Task description cannot be empty')),
              );
              return;
            }

            // Validate for emojis
            if (TextValidators.containsEmoji(finalText)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Task description cannot contain emojis'),
                  backgroundColor: Colors.red,
                ),
              );
              return;
            }

            Navigator.pop(context, {
              'text': finalText,
              'quantity': _quantity,
            });
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

class ChipOption {
  final String value;
  final String label;
  final IconData? icon;
  final String? description;

  const ChipOption({
    required this.value,
    required this.label,
    this.icon,
    this.description,
  });
}

class QuickSelectChips extends StatelessWidget {
  final List<ChipOption> options;
  final Set<String> selectedValues; // for multi-select
  final String? selectedValue; // for single-select
  final Function(String) onToggle;
  final bool multiSelect;
  final bool cardStyle; // Large card buttons vs compact chips

  const QuickSelectChips({
    super.key,
    required this.options,
    this.selectedValues = const {},
    this.selectedValue,
    required this.onToggle,
    this.multiSelect = true,
    this.cardStyle = false,
  });

  bool _isSelected(String value) {
    return multiSelect
        ? selectedValues.contains(value)
        : selectedValue == value;
  }

  @override
  Widget build(BuildContext context) {
    if (cardStyle) {
      return _buildCardStyle();
    } else {
      return _buildChipStyle();
    }
  }

  Widget _buildChipStyle() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: options.map((option) {
        final isSelected = _isSelected(option.value);
        return AnimatedScale(
          scale: isSelected ? 1.0 : 0.95,
          duration: const Duration(milliseconds: 150),
          child: InkWell(
            onTap: () => onToggle(option.value),
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF2563EB)
                    : const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF2563EB)
                      : const Color(0xFFE5E7EB),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (option.icon != null) ...[
                    Icon(
                      option.icon,
                      size: 20,
                      color: isSelected ? Colors.white : const Color(0xFF6B7280),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    option.label,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: isSelected ? Colors.white : const Color(0xFF374151),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCardStyle() {
    return Column(
      children: options.map((option) {
        final isSelected = _isSelected(option.value);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AnimatedScale(
            scale: isSelected ? 1.0 : 0.98,
            duration: const Duration(milliseconds: 150),
            child: InkWell(
              onTap: () => onToggle(option.value),
              borderRadius: BorderRadius.circular(16),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFFEFF6FF)
                      : const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF2563EB)
                        : const Color(0xFFE5E7EB),
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    if (option.icon != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF2563EB)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          option.icon,
                          size: 24,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF2563EB),
                        ),
                      ),
                      const SizedBox(width: 16),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            option.label,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? const Color(0xFF1E40AF)
                                  : const Color(0xFF111827),
                            ),
                          ),
                          if (option.description != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              option.description!,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF6B7280),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (isSelected)
                      const Icon(
                        Icons.check_circle,
                        color: Color(0xFF2563EB),
                        size: 24,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

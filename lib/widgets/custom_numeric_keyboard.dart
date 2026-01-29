import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Custom numeric keyboard like PhonePe for PIN entry
class CustomNumericKeyboard extends StatelessWidget {
  final Function(String) onNumberPressed;
  final VoidCallback onBackspacePressed;
  final VoidCallback? onSubmitPressed; // New submit callback

  const CustomNumericKeyboard({
    super.key,
    required this.onNumberPressed,
    required this.onBackspacePressed,
    this.onSubmitPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: 1, 2, 3
          _buildNumberRow(['1', '2', '3']),
          const SizedBox(height: 12),

          // Row 2: 4, 5, 6
          _buildNumberRow(['4', '5', '6']),
          const SizedBox(height: 12),

          // Row 3: 7, 8, 9
          _buildNumberRow(['7', '8', '9']),
          const SizedBox(height: 12),

          // Row 4: backspace, 0, tick/submit
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Backspace button (moved to left)
              Expanded(
                child: _buildKey(
                  null,
                  icon: LucideIcons.delete,
                  onTap: onBackspacePressed,
                ),
              ),

              // 0 button
              Expanded(
                child: _buildKey('0', onTap: () => onNumberPressed('0')),
              ),

              // Submit/Tick button (new - on right)
              Expanded(
                child: _buildKey(
                  null,
                  icon: Icons.verified,
                  iconColor: const Color(0xFF2563EB),
                  iconSize: 36,
                  onTap: onSubmitPressed ?? () {}, // Use callback if provided
                  isSubmit: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNumberRow(List<String> numbers) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: numbers.map((number) {
        return Expanded(
          child: _buildKey(number, onTap: () => onNumberPressed(number)),
        );
      }).toList(),
    );
  }

  Widget _buildKey(
    String? text, {
    IconData? icon,
    Color? iconColor,
    double iconSize = 24,
    bool isSubmit = false,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: _AnimatedKeyButton(
        onTap: onTap,
        isSubmit: isSubmit,
        child: icon != null
            ? Icon(
                icon,
                size: iconSize,
                color: iconColor ?? Colors.black87,
              )
            : Text(
                text!,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
      ),
    );
  }
}

/// Animated button with scale effect and haptic feedback
class _AnimatedKeyButton extends StatefulWidget {
  final VoidCallback onTap;
  final bool isSubmit;
  final Widget child;

  const _AnimatedKeyButton({
    required this.onTap,
    required this.isSubmit,
    required this.child,
  });

  @override
  State<_AnimatedKeyButton> createState() => _AnimatedKeyButtonState();
}

class _AnimatedKeyButtonState extends State<_AnimatedKeyButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.92).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    // Haptic feedback
    HapticFeedback.selectionClick();
    
    // Execute callback immediately (don't wait for animation)
    widget.onTap();
    
    // Animate button press (non-blocking)
    _controller.forward().then((_) {
      _controller.reverse();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _handleTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              color: widget.isSubmit 
                  ? Colors.white 
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(child: widget.child),
          ),
        ),
      ),
    );
  }
}

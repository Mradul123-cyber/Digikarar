import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'custom_numeric_keyboard.dart';

/// Reusable 6-digit PIN entry widget with UPI-like UI
class PinInputWidget extends StatefulWidget {
  final Function(String) onCompleted;
  final Function(String)? onChanged;
  final bool isError;
  final String? errorMessage;
  final bool enabled;
  final bool autoFocus;
  final Widget? infoWidget;

  const PinInputWidget({
    super.key,
    required this.onCompleted,
    this.onChanged,
    this.isError = false,
    this.errorMessage,
    this.enabled = true,
    this.autoFocus = true,
    this.infoWidget,
  });

  @override
  State<PinInputWidget> createState() => _PinInputWidgetState();
}

class _PinInputWidgetState extends State<PinInputWidget> {
  final List<TextEditingController> _controllers = List.generate(
    6,
    (index) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(
    6,
    (index) => FocusNode(),
  );
  int _currentIndex = 0;
  String _localErrorMessage = ''; // Local error for incomplete PIN

  @override
  void initState() {
    super.initState();
    if (widget.autoFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusNodes[0].requestFocus();
        setState(() {
          _currentIndex = 0;
        });
      });
    }

    // Track focus changes
    for (int i = 0; i < 6; i++) {
      final index = i;
      _focusNodes[index].addListener(() {
        if (_focusNodes[index].hasFocus) {
          setState(() {
            _currentIndex = index;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onNumberPressed(String number) {
    // Clear local error when user starts typing
    if (_localErrorMessage.isNotEmpty) {
      setState(() {
        _localErrorMessage = '';
      });
    }

    if (_currentIndex < 6 && _controllers[_currentIndex].text.isEmpty) {
      setState(() {
        _controllers[_currentIndex].text = number;
      });

      // Move to next field (no auto-submit)
      if (_currentIndex < 5) {
        _focusNodes[_currentIndex + 1].requestFocus();
      }

      // Call onChanged callback
      if (widget.onChanged != null) {
        final currentPin = _controllers.map((c) => c.text).join();
        widget.onChanged!(currentPin);
      }
    }
  }

  void _onSubmitPressed() {
    final pin = _controllers.map((c) => c.text).join();
    // Only submit if all 6 digits are entered
    if (pin.length == 6) {
      setState(() {
        _localErrorMessage = '';
      });
      widget.onCompleted(pin);
    } else {
      // Show error for incomplete PIN
      setState(() {
        _localErrorMessage = 'Please enter all 6 digits';
      });
    }
  }

  void _onBackspacePressed() {
    if (_currentIndex >= 0) {
      if (_controllers[_currentIndex].text.isNotEmpty) {
        // Clear current field
        setState(() {
          _controllers[_currentIndex].clear();
        });
      } else if (_currentIndex > 0) {
        // Move to previous field and clear it
        _focusNodes[_currentIndex - 1].requestFocus();
        setState(() {
          _controllers[_currentIndex - 1].clear();
        });
      }

      // Call onChanged callback
      if (widget.onChanged != null) {
        final currentPin = _controllers.map((c) => c.text).join();
        widget.onChanged!(currentPin);
      }
    }
  }

  void clearPin() {
    for (var controller in _controllers) {
      controller.clear();
    }
    setState(() {
      _currentIndex = 0;
      _localErrorMessage = ''; // Clear local error
    });
    _focusNodes[0].requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(6, (index) {
            return Flexible(
              child: Container(
                margin: EdgeInsets.symmetric(
                  horizontal: 4,
                ),
                constraints: BoxConstraints(
                  maxWidth: 48,
                  minWidth: 40,
                ),
                height: 56,
                child: TextField(
                  controller: _controllers[index],
                  focusNode: _focusNodes[index],
                  enabled: widget.enabled,
                  readOnly: true,
                  showCursor: false,
                  textAlign: TextAlign.center,
                  obscureText: true,
                  obscuringCharacter: '●',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: InputDecoration(
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: (widget.isError || _localErrorMessage.isNotEmpty)
                            ? Colors.red
                            : const Color(0xFFE5E7EB),
                        width: 2,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: (widget.isError || _localErrorMessage.isNotEmpty)
                            ? Colors.red
                            : const Color(0xFFE5E7EB),
                        width: 2,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: (widget.isError || _localErrorMessage.isNotEmpty)
                            ? Colors.red
                            : const Color(0xFF2563EB),
                        width: 2,
                      ),
                    ),
                    filled: true,
                    fillColor: widget.enabled
                        ? ((widget.isError || _localErrorMessage.isNotEmpty)
                            ? Colors.red.shade50
                            : Colors.white)
                        : Colors.grey.shade100,
                  ),
                  onTap: () {
                    _focusNodes[index].requestFocus();
                  },
                ),
              ),
            );
          }),
        ),
        // Show error message (either from widget or local)
        if ((widget.errorMessage != null && widget.errorMessage!.isNotEmpty) || _localErrorMessage.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              widget.errorMessage?.isNotEmpty == true 
                  ? widget.errorMessage! 
                  : _localErrorMessage,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
          ),

        const SizedBox(height: 16),

        // Info widget (warning/notice box)
        if (widget.infoWidget != null) widget.infoWidget!,

        if (widget.infoWidget != null) const SizedBox(height: 16),

        // Custom numeric keyboard
        if (widget.enabled)
          CustomNumericKeyboard(
            onNumberPressed: _onNumberPressed,
            onBackspacePressed: _onBackspacePressed,
            onSubmitPressed: _onSubmitPressed,
          ),
      ],
    );
  }
}

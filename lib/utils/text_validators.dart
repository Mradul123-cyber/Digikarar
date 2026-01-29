/// Text validation utilities for DigiKarar
/// Ensures professional, legal-compliant text input

class TextValidators {
  /// Regex to detect emojis and symbols
  /// Covers most emoji ranges and special symbols
  static final RegExp _emojiRegex = RegExp(
    r'[\u{1F600}-\u{1F64F}]|' // Emoticons
    r'[\u{1F300}-\u{1F5FF}]|' // Misc Symbols and Pictographs
    r'[\u{1F680}-\u{1F6FF}]|' // Transport and Map
    r'[\u{1F1E0}-\u{1F1FF}]|' // Flags
    r'[\u{2600}-\u{26FF}]|'   // Misc symbols
    r'[\u{2700}-\u{27BF}]|'   // Dingbats
    r'[\u{1F900}-\u{1F9FF}]|' // Supplemental Symbols
    r'[\u{1FA00}-\u{1FA6F}]|' // Chess Symbols
    r'[\u{1FA70}-\u{1FAFF}]|' // Symbols Extended-A
    r'[\u{FE00}-\u{FE0F}]|'   // Variation Selectors
    r'[\u{1F018}-\u{1F270}]|' // Various asian characters
    r'[\u{238C}-\u{2454}]|'   // Misc items
    r'[\u{20D0}-\u{20FF}]',   // Combining Diacritical Marks
    unicode: true,
  );

  /// Check if text contains emojis
  static bool containsEmoji(String text) {
    return _emojiRegex.hasMatch(text);
  }

  /// Validate text for legal documents (no emojis)
  /// Returns error message if invalid, null if valid
  static String? validateLegalText(String text, {String fieldName = 'Text'}) {
    if (text.trim().isEmpty) {
      return null; // Empty is handled by required field validation
    }

    if (containsEmoji(text)) {
      return '$fieldName cannot contain emojis or special symbols';
    }

    return null; // Valid
  }

  /// Remove emojis from text (fallback cleanup)
  static String removeEmojis(String text) {
    return text.replaceAll(_emojiRegex, '');
  }


  /// Validate name fields (stricter)
  static String? validateName(String name) {
    if (name.trim().isEmpty) {
      return 'Name is required';
    }

    if (containsEmoji(name)) {
      return 'Name cannot contain emojis or special symbols';
    }

    // Only letters, spaces, dots, hyphens
    final namePattern = RegExp(r'^[\p{L}\s\.\-]+$', unicode: true);
    if (!namePattern.hasMatch(name)) {
      return 'Name can only contain letters, spaces, dots, and hyphens';
    }

    return null;
  }

  /// Validate description/job fields
  static String? validateDescription(String description, {int? maxLength}) {
    if (description.trim().isEmpty) {
      return 'Description is required';
    }

    if (containsEmoji(description)) {
      return 'Description cannot contain emojis';
    }

    if (maxLength != null && description.length > maxLength) {
      return 'Description must be under $maxLength characters';
    }

    return null;
  }

  /// Validate scope of work custom items
  static String? validateScopeItem(String item) {
    if (item.trim().isEmpty) {
      return 'Scope item cannot be empty';
    }

    if (item.length > 100) {
      return 'Scope item must be under 100 characters';
    }

    if (containsEmoji(item)) {
      return 'Scope items cannot contain emojis';
    }

    return null;
  }

  /// Validate address fields
  static String? validateAddress(String address) {
    if (address.trim().isEmpty) {
      return null; // Optional field
    }

    if (containsEmoji(address)) {
      return 'Address cannot contain emojis';
    }

    return null;
  }
}

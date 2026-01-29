import 'package:image_picker/image_picker.dart';

// User's role in the agreement
enum AgreementRole {
  serviceProvider, // User is providing the service
  client,         // User is hiring someone
}

// Payment milestone for custom payment plans
class PaymentMilestone {
  String id;
  String name;
  int amount;
  DateTime expectedDate;
  String description;
  int order;

  PaymentMilestone({
    required this.id,
    required this.name,
    required this.amount,
    required this.expectedDate,
    this.description = '',
    required this.order,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'amount': amount,
      'expectedDate': expectedDate.toIso8601String(),
      'description': description,
      'order': order,
    };
  }
}

// Scope item with quantity and customizable text
class ScopeItem {
  String templateId; // Original template ID
  String text; // Display text (can be edited)
  int quantity; // Quantity/number
  String unit; // Unit (e.g., "fans", "rooms", "sqft")

  ScopeItem({
    required this.templateId,
    required this.text,
    required this.quantity,
    required this.unit,
  });

  Map<String, dynamic> toMap() {
    return {
      'templateId': templateId,
      'text': text,
      'quantity': quantity,
      'unit': unit,
    };
  }

  factory ScopeItem.fromMap(Map<String, dynamic> map) {
    return ScopeItem(
      templateId: map['templateId'] ?? '',
      text: map['text'] ?? '',
      quantity: map['quantity'] ?? 1,
      unit: map['unit'] ?? '',
    );
  }
}

class AgreementWizardData {
  // Step 0: Creator's Details (if not in profile)
  String userPincode = ''; // Creator's PIN code (from profile or Step 0)
  String userState = ''; // Creator's state (from profile or Step 0)
  String userCity = ''; // Creator's city (from profile or Step 0)
  String userAddress = ''; // Creator's address (from profile or Step 0)
  
  // Step 1: Other Party Details (Client or Service Provider)
  String clientName = ''; // Optional - will auto-fetch from profile on acceptance
  String clientPhone = '';
  String fullPhoneNumber = '';
  String clientPincode = ''; // Optional - will auto-fetch from profile on acceptance
  String clientState = ''; // Optional - will auto-fetch from profile on acceptance
  String clientCity = ''; // Optional - will auto-fetch from profile on acceptance
  String clientAddress = ''; // Optional
  bool isPhoneValid = false;

  // Step 2: Job Details
  String agreementTitle = ''; // Optional user-friendly title
  String jobDescription = '';
  DateTime? completionDate;

  // Step 3: Scope of Work (Category-based with quantities)
  String? selectedCategory; // Category ID (e.g., 'plumbing', 'electrical')
  List<ScopeItem> scopeItems = []; // Selected scope items with quantities
  List<String> customScopeItems = []; // User-added custom scope items (free-form)

  // Step 4: Payment Details
  int? totalAmount;
  String paymentType = 'full'; // 'full', 'advance', or 'custom'
  int? advanceAmount;
  List<PaymentMilestone> paymentMilestones = []; // For custom payment plans

  // Step 5: Photos
  List<XFile> photos = [];

  // Emoji validation flags
  bool hasNameError = false;
  bool hasAddressError = false;
  bool hasTitleError = false;
  bool hasDescriptionError = false;
  bool hasDurationSelected = false; // Track if duration was selected

  // Tracking completed steps
  Set<int> completedSteps = {};

  // Step validation methods
  bool isStep0Valid() {
    // PIN code, state, and city are mandatory for legal agreements
    return userPincode.trim().isNotEmpty && 
           userState.trim().isNotEmpty && 
           userCity.trim().isNotEmpty;
  }

  bool isStep1Valid() {
    // Only phone number is required
    // Name and city are optional - will be auto-filled when other party accepts
    // BUT if user enters data, it must not have emojis
    return isPhoneValid && !hasNameError && !hasAddressError;
  }


  bool isStep2Valid() {
    // Job description AND duration selection required
    return jobDescription.trim().isNotEmpty && 
           hasDurationSelected && // Must select a duration option
           !hasTitleError &&  // Block if title has emojis
           !hasDescriptionError; // Block if description has emojis
  }

  bool isStep3Valid() {
    return scopeItems.isNotEmpty || customScopeItems.isNotEmpty;
  }

  bool isStep4Valid() {
    // Check total amount is valid (positive number)
    if (totalAmount == null || totalAmount! <= 0) return false;

    // Validate based on payment type
    if (paymentType == 'advance') {
      // Advance must exist, be positive, and be less than total
      if (advanceAmount == null || advanceAmount! <= 0) return false;
      if (advanceAmount! >= totalAmount!) return false;
    } else if (paymentType == 'custom') {
      // Custom payment plan must have at least one milestone
      if (paymentMilestones.isEmpty) return false;
      
      // Sum of milestones must equal total amount
      final sum = paymentMilestones.fold<int>(0, (sum, m) => sum + m.amount);
      if (sum != totalAmount!) return false;
    }
    
    return true;
  }

  bool isStep5Valid() {
    // Photos are optional, always valid
    return true;
  }

  // Mark steps
  void markStepComplete(int step) => completedSteps.add(step);
  void markStepIncomplete(int step) => completedSteps.remove(step);

  // Reset all data
  void reset() {
    // Note: userPincode, userState, userCity, and userAddress are NOT reset here
    // They come from the user's profile and should persist
    clientName = '';
    clientPhone = '';
    clientPincode = '';
    clientState = '';
    clientCity = '';
    clientAddress = '';
    fullPhoneNumber = '';
    isPhoneValid = false;
    isPhoneValid = false;
    agreementTitle = '';
    jobDescription = '';
    completionDate = null;
    selectedCategory = null;
    scopeItems.clear();
    customScopeItems.clear();
    totalAmount = null;
    paymentType = 'full';
    advanceAmount = null;
    paymentMilestones.clear();
    photos.clear();
    completedSteps.clear();
  }

  // Get scope as list of strings for Firestore and PDF
  List<String> getScopeList() {
    List<String> result = [];
    
    // Add category-based scope items with their text
    for (var item in scopeItems) {
      result.add(item.text);
    }
    
    // Add custom scope items
    result.addAll(customScopeItems);
    
    return result;
  }
}

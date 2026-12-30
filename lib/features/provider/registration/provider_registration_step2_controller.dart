import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../services/expertise_field_service.dart';
import '../../../services/file_service.dart';
import '../models/provider_registration_model.dart';
import '../../../core/validators/field_validators.dart';
import '../../../core/validators/commercial_registration_validator.dart';

/// Controller for Step 2 of Provider registration: Identity type,
/// expertise details, and verification document.
///
/// Three paths depending on [identityType]:
/// - 'company'      -> Commercial Registration number (String, 10 digits)
/// - 'expert'        -> upload credentials (as Base64)
/// - 'normalPerson'  -> no document, phone OTP instead (handled in Step 3)
class ProviderRegistrationStep2Controller {
  // ---- Identity type ----
  String? identityType; // 'company' / 'normalPerson' / 'expert'

  // ---- Field of expertise (predefined list, matches Product Backlog #54) ----
  final ExpertiseFieldService expertiseFieldService = ExpertiseFieldService();

List<ExpertiseField> expertiseFields = [];

bool isLoadingFields = false;
String? fieldsLoadError;

String? selectedField;

  // ---- Experience & background ----
  int experienceYears = 0;
  static const int maxExperienceYears =
      50; // Shown instead of experience years when identityType is 'company'.
  final companyNameController = TextEditingController();
  final backgroundController = TextEditingController();

  /// Maximum length of the professional background, so a very long
  /// paragraph doesn't break the Provider account card's layout.
  static const int maxBackgroundLength = 300;

  /// Company name: same counter pattern as the background below.
  int get companyNameCharsLeft =>
      FieldValidators.maxCompanyNameLength -
      companyNameController.text.trim().length;

  bool get isCompanyNameTooLong => companyNameCharsLeft < 0;

  /// Characters left before the limit; goes negative once exceeded,
  /// which is what turns the counter red in the View.
  int get backgroundCharsLeft =>
      maxBackgroundLength - backgroundController.text.trim().length;

  bool get isBackgroundTooLong => backgroundCharsLeft < 0;

  // ---- Commercial Registration number (Company only) ----
  final crNumberController = TextEditingController();

  /// The CR number as typed (digits only, thanks to the field's
  /// formatters).
  String get crNumber => crNumberController.text.trim();

  bool get isCrNumberValid => CommercialRegistrationValidator.isValid(crNumber);

  // ---- Verification document (Expert only) ----
  File? selectedDocument;

  /// Set by pickDocument() if FileService validation fails (wrong type
  /// or too large), so the View can show the exact reason to the user.
  String? documentError;

  // ---- Agreement ----
  bool agreedToTerms = false;

  final _picker = ImagePicker();

  /// Picks an image from the gallery and validates it via FileService
  /// (type + size) before accepting it.
  Future<void> pickDocument() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (picked == null) return;

    final file = File(picked.path);
    final error = FileService.validateFile(file);

    if (error != null) {
      documentError = error;
      selectedDocument = null;
    } else {
      documentError = null;
      selectedDocument = file;
    }
  }

  /// Converts the selected document to Base64 via FileService, for
  /// storage directly in Firestore.
  String? convertDocumentToBase64() {
    if (selectedDocument == null) return null;
    return FileService.fileToBase64(selectedDocument!);
  }

  /// Whether the Continue button should be enabled. Requirements differ
  /// by identity type: Company needs a valid CR number, Expert a valid
  /// document; Normal Person neither (verified via OTP in Step 3).
  bool get canContinue {
    if (identityType == null) return false;
    if (identityType != 'normalPerson' && selectedField == null) {
      return false;
    }
    if (identityType == 'company' &&
        companyNameController.text.trim().isEmpty) {
      return false;
    }
    if (identityType == 'company' && isCompanyNameTooLong) return false;
    if (identityType != 'normalPerson' &&
        backgroundController.text.trim().isEmpty) {
      return false;
    }
    if (identityType != 'normalPerson' && isBackgroundTooLong) return false;
    if (!agreedToTerms) return false;

    if (identityType == 'company') return isCrNumberValid;
    if (identityType == 'expert') {
      return selectedDocument != null && documentError == null;
    }
    // normalPerson: no document required here.
    return true;
  }

  String? validateSelections() {
    if (identityType == null) return 'الرجاء اختيار نوع الهوية';
    if (identityType != 'normalPerson' && selectedField == null) {
      return 'الرجاء اختيار مجال الخبرة';
    }
    if (identityType == 'company' &&
        companyNameController.text.trim().isEmpty) {
      return 'الرجاء إدخال اسم الشركة';
    }
    if (identityType == 'company' && isCompanyNameTooLong) {
      return FieldValidators.companyNameTooLongMessage;
    }
    if (identityType != 'normalPerson' &&
        backgroundController.text.trim().isEmpty) {
      return identityType == 'company'
          ? 'الرجاء إدخال نبذة عن الشركة'
          : 'الرجاء إدخال الخلفية المهنية';
    }
    if (identityType != 'normalPerson' && isBackgroundTooLong) {
      final label = identityType == 'company' ? 'النبذة' : 'الخلفية المهنية';
      return '$label يجب ألا تتجاوز $maxBackgroundLength حرف';
    }
    if (identityType == 'company') {
      final crError = CommercialRegistrationValidator.validate(crNumber);
      if (crError != null) return crError;
    }
    if (identityType == 'expert') {
      if (selectedDocument == null) return 'الرجاء رفع الشهادة أو المؤهل';
      if (documentError != null) return documentError;
    }
    if (!agreedToTerms) return 'يجب الموافقة على اتفاقية استخدام دؤوب للمتابعة';
    return null;
  }

  void collectInto(ProviderRegistrationModel data) {
  data.identityType = identityType!;

  // Store the field's id, not its Arabic name: renaming a field in
  // Firestore then updates every account, and Providers stay filterable
  // by expertise. The name is resolved for display only.
  data.fieldsOfExpertise = selectedField == null ? [] : [selectedField!];

  data.companyName = identityType == 'company'
      ? companyNameController.text.trim()
      : '';

  data.experience = identityType == 'expert' ? experienceYears : 0;
   data.professionalBackground = identityType == 'normalPerson'
      ? ''
      : backgroundController.text.trim();

  // Kept as a String (never an int), Company only.
  data.commercialRegistrationNumber =
      identityType == 'company' ? crNumber : null;
}

  void dispose() {
    backgroundController.dispose();
    companyNameController.dispose();
    crNumberController.dispose();
  }
Future<void> loadExpertiseFields() async {
  isLoadingFields = true;
  fieldsLoadError = null;

  try {
    expertiseFields = await expertiseFieldService.getActiveFields();
  } catch (_) {
    fieldsLoadError = 'تعذر تحميل مجالات الخبرة. حاول مرة أخرى.';
  } finally {
    isLoadingFields = false;
  }
}
}

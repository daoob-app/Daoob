import 'dart:typed_data';

import '../../../core/validators/commercial_registration_validator.dart';
import '../../../services/file_service.dart';
import 'admin_user_model.dart';

/// Read-only snapshot of one Provider's verification request, as the
/// Admin sees it (R87 - R95).
///
/// Built from providers/{uid} only, using the exact field names the
/// Provider registration flow already writes (see ProviderModel):
///   firstName, lastName, email, phone, avatarAsset, identityType,
///   companyName, experience, fieldsOfExpertise (or the older
///   fieldOfExpertise), professionalBackground, rating,
///   verificationDocumentBase64, verificationStatus.
///
/// Only Company and Expert Providers go through document verification:
/// a Company submits its Commercial Registration (CR), an Expert submits
/// credentials/certificates. Both are stored in the same field
/// (verificationDocumentBase64) as one JPG/PNG image; identityType is
/// what tells the two workflows apart.
///
/// Every field is parsed defensively (missing or wrongly-typed values
/// become empty instead of crashing), like AdminUserModel, so one
/// incomplete account can never break the Admin screens. ProviderModel
/// is deliberately not reused because ProviderModel.fromMap throws when
/// dateOfBirth is missing.
class AdminProviderVerificationModel {
  // identityType values written by Provider registration.
  static const String typeCompany = 'company';
  static const String typeExpert = 'expert';

  /// The Provider types that submit a verification document.
  static const List<String> reviewableTypes = [typeCompany, typeExpert];

  // verificationStatus values.
  static const String statusPending = 'pending';
  static const String statusApproved = 'approved';
  static const String statusRejected = 'rejected';

  final String uid;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String avatarAsset;

  /// 'company' or 'expert'.
  final String identityType;

  /// Company only.
  final String companyName;

  /// Years of experience. Collected for Experts only.
  final int experience;

  /// Stored expertise field ids (display names are resolved separately
  /// through ExpertiseFieldService).
  final List<String> fieldIds;

  /// Expert: professional background. Company: "about the company".
  final String professionalBackground;

  /// The stored rating, or null when the document has no rating value.
  final double? rating;

  /// The value exactly as stored ('' when missing).
  final String storedVerificationStatus;

  /// The submitted CR / credentials image, Base64-encoded ('' if none).
  /// New Company registrations have no image (see crNumber).
  final String documentBase64;

  /// Company: the Commercial Registration number ('' if none -- older
  /// Company accounts only have the CR image).
  final String crNumber;

  const AdminProviderVerificationModel({
    required this.uid,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.avatarAsset,
    required this.identityType,
    required this.companyName,
    required this.experience,
    required this.fieldIds,
    required this.professionalBackground,
    required this.rating,
    required this.storedVerificationStatus,
    required this.documentBase64,
    this.crNumber = '',
  });

  factory AdminProviderVerificationModel.fromMap(
    String uid,
    Map<String, dynamic> map,
  ) {
    String read(String key) => AdminUserModel.readString(map, key);

    final experienceValue = map['experience'];
    final ratingValue = map['rating'];

    return AdminProviderVerificationModel(
      uid: uid,
      firstName: read('firstName'),
      lastName: read('lastName'),
      email: read('email'),
      phone: read('phone'),
      avatarAsset: read('avatarAsset'),
      identityType: read('identityType'),
      companyName: read('companyName'),
      experience: experienceValue is num ? experienceValue.toInt() : 0,
      fieldIds: _readFieldIds(map),
      professionalBackground: read('professionalBackground'),
      rating: ratingValue is num ? ratingValue.toDouble() : null,
      storedVerificationStatus: read('verificationStatus'),
      documentBase64: read('verificationDocumentBase64'),
      crNumber: read('commercialRegistrationNumber').trim(),
    );
  }

  /// fieldsOfExpertise (list of ids), falling back to the older single
  /// 'fieldOfExpertise' String -- same fallback ProviderModel uses.
  static List<String> _readFieldIds(Map<String, dynamic> map) {
    final list = map['fieldsOfExpertise'];
    if (list is List) {
      return list
          .whereType<String>()
          .map((id) => id.trim())
          .where((id) => id.isNotEmpty)
          .toList();
    }
    final single = AdminUserModel.readString(map, 'fieldOfExpertise');
    return single.isEmpty ? const [] : [single];
  }

  String get fullName => '$firstName $lastName'.trim();

  /// Used to sort the list; falls back to the company name, then email.
  String get sortKey {
    if (fullName.isNotEmpty) return fullName;
    if (companyName.isNotEmpty) return companyName;
    return email;
  }

  bool get isCompany => identityType == typeCompany;
  bool get isExpert => identityType == typeExpert;

  /// The status the rest of the app works with. A missing value is read
  /// as 'approved', exactly as ProviderModel does ("a missing value must
  /// never read as 'pending'"), so accounts created before the field
  /// existed are never shown as waiting for review.
  String get verificationStatus => storedVerificationStatus.isEmpty
      ? statusApproved
      : storedVerificationStatus;

  bool get isPending => verificationStatus == statusPending;

  /// A stored image (Expert credentials, or an older Company's CR).
  bool get hasDocumentImage => documentBase64.isNotEmpty;

  /// A Company that registered with a valid CR number.
  bool get hasValidCrNumber =>
      isCompany && CommercialRegistrationValidator.isValid(crNumber);

  /// Something the Admin can review: an image, or a Company's valid CR
  /// number. Used by the list badge and the approval guard.
  bool get hasDocument => hasDocumentImage || hasValidCrNumber;

  /// The document as image bytes, or null when there is no document or
  /// the stored text is not valid Base64. Uses the shared FileService
  /// helper that registration's encoder pairs with.
  Uint8List? decodeDocument() {
    if (!hasDocumentImage) return null;
    final bytes = FileService.base64ToBytes(documentBase64);
    if (bytes == null || bytes.isEmpty) return null;
    return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  }
}

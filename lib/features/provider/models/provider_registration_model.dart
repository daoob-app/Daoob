class ProviderRegistrationModel {
  // ---- Step 1: Basic Info ----
  String firstName = '';
  String lastName = '';
  String email = '';
  String phone = '';
  DateTime? dateOfBirth;
  String password = '';
  
  // ---- Step 3: OTP ----
  // Kept here (not in the Step 3 controller) so that leaving Step 3 and
  // coming back within the cooldown reuses the code already sent
  // instead of sending a new one.
  String? otpSentToPhone; // international format, e.g. +9665XXXXXXXX
  DateTime? otpSentAt;

  // ---- Step 2: Identity & Expertise ----
  String identityType = ''; // 'company' / 'normalPerson' / 'expert'
  List<String> fieldsOfExpertise = [];
  int experience = 0;
  String companyName = '';
  String professionalBackground = '';

  // Verification document (Expert: credentials; older Company accounts:
  // CR image), stored as a Base64 string directly in Firestore (via
  // FileService). New Company registrations send no image.
  String? verificationDocumentBase64;

  // Company only: the Commercial Registration number, 10 digits starting
  // with 1, 2 or 7 (see CommercialRegistrationValidator). Kept as a
  // String; null for Expert and Normal Person.
  String? commercialRegistrationNumber;
}

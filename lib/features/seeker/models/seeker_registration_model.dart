/// Carries the Seeker's registration data across the three signup steps.
///
/// This is intentionally separate from SeekerModel (in this same folder):
/// SeekerModel represents a saved Firestore document (has a uid, a
/// server-generated rating, a portfolio built up over time). This model
/// represents the in-progress form data as the person moves through
/// Step 1 -> Step 2 -> Step 3, before any of that exists yet.
///
/// The real Firebase Auth account and Firestore document are only
/// created once, at the end of Step 3 -- this avoids creating an
/// orphaned auth account if someone abandons the form partway through.
class SeekerRegistrationModel {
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
  
  // ---- Step 2: Skills ----
  List<String> skills = [];

  // ---- Step 3: Availability ----
  List<String> availableDays = [];
  String timePeriod = '';
  int weeklyHours = 0;
}

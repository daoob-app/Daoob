import '../models/seeker_registration_model.dart';
import '../../../services/skill_service.dart';

/// Controller for Step 2 of Seeker registration: Skills + Availability + Agreement.
class SeekerRegistrationStep2Controller {
  // ---- Skills ----
  // Keys are the canonical English category names (matching the Product
  // Backlog / saved to Firestore); values are the Arabic labels shown to
  // the Seeker.
  
  // ---- Skills ----
  final SkillService _skillService = SkillService();

  List<SeekerSkill> availableSkills = [];
  final List<String> selectedSkills = [];

  Future<void> loadSkills() async {
    availableSkills = await _skillService.getActiveSkills();
  }

  void toggleSkill(String skillId) {
    if (selectedSkills.contains(skillId)) {
      selectedSkills.remove(skillId);
    } else {
      selectedSkills.add(skillId);
    }
  }


  // ---- Availability ----
  static const List<String> weekDays = [
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];

  static const List<String> timePeriods = ['صباحًا', 'بعد الظهر', 'مساءً'];

  final List<String> selectedDays = [];
  String? selectedTimePeriod;
  int weeklyHours = 5;
  static const int maxWeeklyHours = 40;

  void toggleDay(String day) {
    if (selectedDays.contains(day)) {
      selectedDays.remove(day);
    } else {
      selectedDays.add(day);
    }
  }

  // ---- Agreement ----
  bool agreedToTerms = false;

  /// Whether the Continue button should currently be enabled.
  /// The agreement checkbox specifically gates the button itself (not
  /// just a validation error on tap), per the design requirement.
  bool get canContinue =>
      selectedSkills.isNotEmpty &&
      selectedDays.isNotEmpty &&
      selectedTimePeriod != null &&
      agreedToTerms;

  /// Returns an error message for whichever selection is still missing
  /// (used defensively; canContinue should already prevent reaching here
  /// with something missing).
  ///
  String? validateSelections() {
    if (selectedSkills.isEmpty) {
      return 'الرجاء اختيار مهارة واحدة على الأقل';
    }

    if (selectedDays.isEmpty) {
      return 'الرجاء اختيار يوم واحد على الأقل';
    }

    if (selectedTimePeriod == null) {
      return 'الرجاء اختيار الفترة المفضلة';
    }

    if (!agreedToTerms) {
      return 'يجب الموافقة على اتفاقية استخدام دؤوب للمتابعة';
    }

    return null;
  }

  void collectInto(SeekerRegistrationModel data) {
    // Store the skill ids (like expertise fields). The Arabic names are
    // looked up from the `skills` collection when a screen shows them,
    // so renaming a skill in Firestore updates every account at once.
    data.skills = availableSkills
        .where((skill) => selectedSkills.contains(skill.id))
        .map((skill) => skill.id)
        .toList();

    data.availableDays = List<String>.from(selectedDays);
    data.timePeriod = selectedTimePeriod!;
    data.weeklyHours = weeklyHours;
  }
}

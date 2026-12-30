import 'package:flutter/material.dart';

import '../../../services/auth_service.dart';
import '../../../services/skill_service.dart';
import '../models/provider_opportunity_model.dart';
import '../../work/work_rules.dart';

class ProviderCreateOpportunityController {
  final AuthService _authService = AuthService();

  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final paymentController = TextEditingController();

  DateTime? deadline;

  /// Revisions per opportunity: fixed for every opportunity (the rule
  /// will be written in the service agreement).
  final int maxRevisions = WorkRules.defaultMaxRevisions;

  /// The Provider allows showing the finished work in the Seeker's
  /// portfolio. Off by default.
  bool allowPortfolio = false;

  /// «إعادة نشر الفرصة»: fills the form with an earlier opportunity.
  /// The deadline is left empty on purpose -- the old one has passed.
  void fillFrom(ProviderOpportunityModel opportunity) {
    titleController.text = opportunity.title;
    descriptionController.text = opportunity.description;
    paymentController.text = opportunity.paymentAmount.toStringAsFixed(0);
    selectedSkills
      ..clear()
      ..addAll(opportunity.requiredSkills);
    allowPortfolio = opportunity.allowPortfolio;
    deadline = opportunity.deadline.isAfter(DateTime.now())
        ? opportunity.deadline
        : null;
  }

  final Set<String> selectedSkills = {};

  final SkillService _skillService = SkillService();

  /// The skills a Provider can require, loaded from the same Firestore
  /// `skills` collection Seekers pick theirs from -- so the names always
  /// match and the Seeker "matches your skills" badge works.
  List<SeekerSkill> availableSkills = [];

  Future<void> loadSkills() async {
    availableSkills = await _skillService.getActiveSkills();
  }

  // Same pattern as the Provider's background in registration step 2:
  // a counter under the field that turns red past the limit.
  static const int maxTitleLength = 60;
  static const int maxDescriptionLength = 500;
  
  // Minimum lengths (after trimming), so a title or description can't be
  // a single word with no real information.
  static const int minTitleLength = 5;
  static const int minDescriptionLength = 20;

  static const String titleTooShortMessage =
      'العنوان يجب أن يتكون من $minTitleLength أحرف على الأقل';
  static const String descriptionTooShortMessage =
      'الوصف يجب أن يتكون من $minDescriptionLength حرفًا على الأقل';

  int get titleCharsLeft =>
      maxTitleLength - titleController.text.trim().length;
  int get descriptionCharsLeft =>
      maxDescriptionLength - descriptionController.text.trim().length;

  bool get isTitleTooLong => titleCharsLeft < 0;
  bool get isDescriptionTooLong => descriptionCharsLeft < 0;
  
  bool get isTitleTooShort =>
      titleController.text.trim().length < minTitleLength;
  bool get isDescriptionTooShort =>
      descriptionController.text.trim().length < minDescriptionLength;

  bool get canCreate {
    final payment = double.tryParse(paymentController.text.trim());

        return !isTitleTooShort &&
        !isTitleTooLong &&
        !isDescriptionTooShort &&
        !isDescriptionTooLong &&
        selectedSkills.isNotEmpty &&
        payment != null &&
        payment > 0 &&
        deadline != null &&
        deadline!.isAfter(DateTime.now());
  }

  String? validate() {
        if (titleController.text.trim().isEmpty) {
      return 'الرجاء إدخال عنوان الفرصة';
    }

    if (isTitleTooShort) {
      return titleTooShortMessage;
    }

    if (isTitleTooLong) {
      return 'العنوان يجب ألا يتجاوز $maxTitleLength حرفًا';
    }

        if (descriptionController.text.trim().isEmpty) {
      return 'الرجاء إدخال وصف الفرصة';
    }

    if (isDescriptionTooShort) {
      return descriptionTooShortMessage;
    }

    if (isDescriptionTooLong) {
      return 'الوصف يجب ألا يتجاوز $maxDescriptionLength حرف';
    }

    if (selectedSkills.isEmpty) {
      return 'الرجاء اختيار مهارة واحدة على الأقل';
    }

    final paymentText = paymentController.text.trim();
    final payment = double.tryParse(paymentText);

    if (payment == null || payment <= 0) {
      return 'الرجاء إدخال مبلغ دفع صحيح';
    }

    if (paymentText.length > 6) {
      return 'مبلغ الدفع يجب ألا يتجاوز 6 خانات';
    }

    if (deadline == null) {
      return 'الرجاء اختيار الموعد النهائي';
    }

    if (!deadline!.isAfter(DateTime.now())) {
      return 'يجب أن يكون الموعد النهائي في المستقبل';
    }

    if (_authService.currentUser == null) {
      return 'انتهت جلسة تسجيل الدخول، الرجاء تسجيل الدخول مرة أخرى';
    }

    return null;
  }

  ProviderOpportunityModel createOpportunity() {
    final validationMessage = validate();

    if (validationMessage != null) {
      throw Exception(validationMessage);
    }

    final uid = _authService.currentUser!.uid;
    final now = DateTime.now();

    return ProviderOpportunityModel(
      id: '',
      providerId: uid,
      title: titleController.text.trim(),
      description: descriptionController.text.trim(),
      requiredSkills: selectedSkills.toList(),
      paymentAmount: double.parse(paymentController.text.trim()),
      postingDate: now,
      deadline: deadline!,
      status: 'published',
      serviceAgreementAccepted: false,
      maxRevisions: maxRevisions,
      allowPortfolio: allowPortfolio,
    );
  }

  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    paymentController.dispose();
  }
}
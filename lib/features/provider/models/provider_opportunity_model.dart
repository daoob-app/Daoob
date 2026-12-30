import 'package:cloud_firestore/cloud_firestore.dart';

import '../../work/work_rules.dart';

class ProviderOpportunityModel {
  final String id;
  final String providerId;
  final String title;
  final String description;
  final List<String> requiredSkills;
  final double paymentAmount;
  final DateTime postingDate;
  final DateTime deadline;
  final String status;
  final bool serviceAgreementAccepted;
  final String? acceptedSeekerId;

  /// How many revisions the Provider may ask for (1-2). Shown to the
  /// Seeker before applying and fixed once published. Older
  /// opportunities without it allow [WorkRules.defaultMaxRevisions].
  final int maxRevisions;

  /// The Provider allowed showing the finished work in the Seeker's portfolio.
  final bool allowPortfolio;

  const ProviderOpportunityModel({
    required this.id,
    required this.providerId,
    required this.title,
    required this.description,
    required this.requiredSkills,
    required this.paymentAmount,
    required this.postingDate,
    required this.deadline,
    required this.status,
    required this.serviceAgreementAccepted,
    this.acceptedSeekerId,
    this.maxRevisions = WorkRules.defaultMaxRevisions,
    this.allowPortfolio = false,
  });

  factory ProviderOpportunityModel.fromMap(
    Map<String, dynamic> map,
    String id,
  ) {
    final postingTimestamp = map['postingDate'];
    final deadlineTimestamp = map['deadline'];

    return ProviderOpportunityModel(
      id: id,
      providerId: map['providerId'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      requiredSkills: List<String>.from(map['requiredSkills'] ?? const []),
      paymentAmount: (map['paymentAmount'] ?? 0).toDouble(),

      postingDate: postingTimestamp is Timestamp
          ? postingTimestamp.toDate()
          : DateTime.now(),

      deadline: deadlineTimestamp is Timestamp
          ? deadlineTimestamp.toDate()
          : DateTime.now(),

      status: map['status'] ?? 'draft',

      serviceAgreementAccepted: map['serviceAgreementAccepted'] ?? false,

      acceptedSeekerId: map['acceptedSeekerId'],

      maxRevisions: map['maxRevisions'] is num
          ? (map['maxRevisions'] as num).toInt().clamp(
              WorkRules.minRevisions,
              WorkRules.maxRevisionsAllowed,
            )
          : WorkRules.defaultMaxRevisions,
          allowPortfolio: map['allowPortfolio'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'providerId': providerId,
      'title': title,
      'description': description,
      'requiredSkills': requiredSkills,
      'paymentAmount': paymentAmount,
      'postingDate': postingDate,
      'deadline': deadline,
      'status': status,
      'serviceAgreementAccepted': serviceAgreementAccepted,
      'acceptedSeekerId': acceptedSeekerId,
      'maxRevisions': maxRevisions,
      'allowPortfolio': allowPortfolio,
    };
  }

  /// The application of the accepted Seeker, if any.
  String? get acceptedApplicationId =>
      acceptedSeekerId == null ? null : '${id}_$acceptedSeekerId';

  /// Published, nobody accepted, and the deadline passed: nobody can
  /// apply any more. Nothing was charged.
  bool get expiredUnfilled =>
      status == 'published' &&
      acceptedSeekerId == null &&
      DateTime.now().isAfter(deadline);

  /// The accepted Seeker missed the deadline (stored 'expired').
  bool get isExpired => status == 'expired';

  /// Can be published again with the same details.
  bool get canRepublish => isExpired || expiredUnfilled;
}


import '../../seeker/models/seeker_application_model.dart';
import '../../work/work_rules.dart';
import '../../seeker/models/seeker_model.dart';
import '../../../services/skill_service.dart';

/// One applicant on one opportunity, as the Provider sees them: the
/// application row joined with the Seeker's public profile, plus the
/// match score the list is sorted by.
///
/// Built by ApplicantReviewService; screens never join these themselves.
class OpportunityApplicantModel {
  // Application status values (same strings stored in Firestore).
  static const String statusPending = 'pending';
  static const String statusAccepted = 'accepted';
  static const String statusRejected = 'rejected';

  /// Stored in `rejectionReason` when an applicant was turned down
  /// automatically because someone else was accepted. The status is a
  /// normal 'rejected' -- the app only keeps three states -- but the
  /// reason lets both sides tell the two cases apart, and lets the
  /// screens show a kinder message for this one.
  static const String reasonFilled = 'filled';
  
  static const String rejectionFilled = 'filled';

  /// The application row itself (stage, version, revisions, dates).
  final SeekerApplicationModel? application;

  final String applicationId;
  final String opportunityId;
  final String seekerId;
  final String status;
  final DateTime appliedAt;

  /// Reason + note the Provider gave when rejecting ('' otherwise).
  final String rejectionReason;
  final String rejectionNote;

  /// Null when the Seeker's profile document could not be read (deleted
  /// account, or rules blocked it). The screens then show the
  /// application row with a "profile unavailable" message instead of
  /// crashing.
  final SeekerModel? seeker;

  /// Work the Seeker submitted after being accepted: links, and images
  /// stored as Base64 (Firebase Storage needs the paid plan).
  final List<String> submittedLinks;
  final List<String> submittedImages;
  final DateTime? submittedAt;

  /// The Provider approved the delivered work (the last timeline step).
  final bool workApproved;
  final DateTime? approvedAt;

  /// 0-100. See ApplicantMatch for how it is calculated.
  final int matchScore;

  /// Required skills of the opportunity this applicant does / doesn't
  /// have, as Arabic names ready to show.
  final List<String> matchedSkills;
  final List<String> missingSkills;

  /// Every skill on the Seeker's profile, as Arabic names (the profile
  /// stores ids).
  final List<String> skillNames;

  const OpportunityApplicantModel({
    required this.applicationId,
    required this.opportunityId,
    required this.seekerId,
    required this.status,
    required this.appliedAt,
    required this.matchScore,
    this.application,
    this.submittedLinks = const [],
    this.submittedImages = const [],
    this.submittedAt,
    this.workApproved = false,
    this.approvedAt,
    this.rejectionReason = '',
    this.rejectionNote = '',
    this.seeker,
    this.matchedSkills = const [],
    this.missingSkills = const [],
    this.skillNames = const [],
  });

  factory OpportunityApplicantModel.from({
    required SeekerApplicationModel application,
    required SeekerModel? seeker,
    required List<String> requiredSkills,
    SkillCatalog? skills,
    String rejectionReason = '',
    String rejectionNote = '',
  }) {
    final catalog = skills ?? SkillCatalog.empty;
    final match = ApplicantMatch.calculate(
      seeker: seeker,
      requiredSkills: requiredSkills,
      skills: catalog,
    );

    return OpportunityApplicantModel(
      application: application,
      applicationId: application.id,
      opportunityId: application.opportunityId,
      seekerId: application.seekerId,
      status: application.status,
      appliedAt: application.appliedAt,
      submittedLinks: application.submittedLinks,
      submittedImages: application.submittedImages,
      submittedAt: application.submittedAt,
      workApproved: application.workApproved,
      approvedAt: application.approvedAt,
      rejectionReason: rejectionReason,
      rejectionNote: rejectionNote,
      seeker: seeker,
      matchScore: match.score,
      matchedSkills: match.matched,
      missingSkills: match.missing,
      skillNames: catalog.namesFor(seeker?.skills ?? const []),
    );
  }

  bool get isPending => status == statusPending;
  bool get isAccepted => status == statusAccepted;
  bool get isRejected => status == statusRejected;

  /// Rejected only because the opportunity was filled by someone else.
  bool get isRejectedBecauseFilled =>
      isRejected && rejectionReason == reasonFilled;

  /// The Seeker has uploaded their work on an accepted application.
  bool get hasSubmittedWork =>
      application?.hasSubmittedWork ??
      (submittedLinks.isNotEmpty || submittedImages.isNotEmpty);

  /// The work stage right now (see WorkClock), '' if not accepted.
  String stageAt(DateTime opportunityDeadline) =>
      application?.stageAt(opportunityDeadline: opportunityDeadline) ?? '';

  /// Work is delivered and still waiting for the Provider's decision
  /// (and not yet approved by itself).
  bool awaitsReview(DateTime opportunityDeadline) =>
      isAccepted && stageAt(opportunityDeadline) == WorkStage.submitted;

  /// Kept for older callers: delivered and not yet approved.
  bool get awaitsApproval => isAccepted && hasSubmittedWork && !workApproved;

  /// Falls back to a placeholder so a missing profile never renders an
  /// empty row.
  String get fullName {
    if (seeker == null) return 'متقدم غير متاح';
    final name = '${seeker!.firstName} ${seeker!.lastName}'.trim();
    return name.isEmpty ? 'بدون اسم' : name;
  }

    String get initial => fullName.isEmpty ? '؟' : fullName.substring(0, 1);

  /// The avatar the Seeker picked, or '' when they never picked one
  /// (the screens then fall back to the first letter of their name).
  String get avatarAsset => seeker?.avatarAsset ?? '';

  double get rating => seeker?.rating ?? 0;
}

/// How well a Seeker fits an opportunity.
///
/// Deliberately simple and explainable, because the Provider sees the
/// number next to the applicant and may be asked to justify it:
///   - 70 points: share of the opportunity's required skills the Seeker
///     has. An opportunity with no required skills gives all 70.
///   - 15 points: availability — 5 per available day, capped at 15.
///   - 15 points: rating out of 5, scaled.
/// A Seeker whose profile could not be read scores 0.
///
/// Ties are broken by application time: when two applicants score the
/// same, whoever applied first is listed first. It is the only rule
/// that is fair, stable between refreshes, and easy to explain.
class ApplicantMatch {
  const ApplicantMatch({
    required this.score,
    required this.matched,
    required this.missing,
  });

  static const int skillsWeight = 70;
  static const int availabilityWeight = 15;
  static const int ratingWeight = 15;

  final int score;
  final List<String> matched;
  final List<String> missing;

  static ApplicantMatch calculate({
    required SeekerModel? seeker,
    required List<String> requiredSkills,
    SkillCatalog? skills,
  }) {
    final catalog = skills ?? SkillCatalog.empty;

    if (seeker == null) {
      return ApplicantMatch(
        score: 0,
        matched: const [],
        missing: catalog.namesFor(requiredSkills),
      );
    }

    // Compared by id: both sides are turned into ids first, so an old
    // document that stored the Arabic name still matches a new one that
    // stores the id. The lists returned are names, for display.
    final seekerSkills = catalog.idsFor(seeker.skills).map(_normalise).toSet();

    final matched = <String>[];
    final missing = <String>[];

    for (final skill in requiredSkills) {
      final name = catalog.nameOf(skill);
      if (seekerSkills.contains(_normalise(catalog.idOf(skill)))) {
        matched.add(name);
      } else {
        missing.add(name);
      }
    }

    final double skillsPart = requiredSkills.isEmpty
        ? skillsWeight.toDouble()
        : skillsWeight * matched.length / requiredSkills.length;

    final double availabilityPart =
        (seeker.availableDays.length * 5).clamp(0, availabilityWeight).toDouble();

    // Everyone gets the same neutral rating part, so a new Seeker is
    // neither punished nor favoured.
    const double ratingPart = (4.0 / 5) * ratingWeight;

    final total = (skillsPart + availabilityPart + ratingPart).round();

    return ApplicantMatch(
      score: total.clamp(0, 100),
      matched: matched,
      missing: missing,
    );
  }

  /// Ignores case and surrounding spaces, in case a value isn't in the
  /// catalog (e.g. the catalog couldn't be read).
  static String _normalise(String value) => value.trim().toLowerCase();
}

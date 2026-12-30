import '../../../services/applicant_review_service.dart';
import '../../../services/work_service.dart';
import '../models/opportunity_applicant_model.dart';
import '../models/provider_opportunity_model.dart';

/// Logic for one applicant's profile: loading it fresh, and taking the
/// accept / reject decision.
class ProviderApplicantProfileController {
  ProviderApplicantProfileController({
    required this.opportunity,
    required this.applicationId,
  });

  final ProviderOpportunityModel opportunity;
  final String applicationId;

  final ApplicantReviewService _service = ApplicantReviewService();

  OpportunityApplicantModel? applicant;

  /// True when the application no longer exists (e.g. the Seeker
  /// cancelled it while this screen was open).
  bool notFound = false;

  /// True when the shown applicant came from the offline cache.
  bool isFromCache = false;

  bool _isLoadingNow = false;

  /// Loads the applicant. Returns null on success, or an Arabic error
  /// message on failure.
  Future<String?> load() async {
    if (_isLoadingNow) return null;
    _isLoadingNow = true;
    try {
      // Time-based changes first (auto-approval, missed deadline), so
      // the profile shows where the work really is. Best effort.
      if (applicant?.isAccepted ?? opportunity.acceptedSeekerId != null) {
        await WorkService().settle(applicationId);
      }
      final result = await _service.getApplicant(
        applicationId: applicationId,
        opportunity: opportunity,
      );
      applicant = result.data;
      isFromCache = result.isFromCache;
      notFound = result.data == null;
      return null;
    } on ApplicantReviewException catch (e) {
      return e.message;
    } finally {
      _isLoadingNow = false;
    }
  }

  /// Only a pending applicant on an unfilled opportunity can be decided
  /// on. Everything else is read-only.
  bool get canDecide =>
      applicant != null &&
      applicant!.isPending &&
      opportunity.acceptedSeekerId == null;

  /// Returns null on success, or an Arabic error message.
  Future<String?> accept() async {
    try {
      await _service.acceptApplicant(
        applicationId: applicationId,
        opportunityId: opportunity.id,
      );
      return null;
    } on ApplicantReviewException catch (e) {
      return e.message;
    }
  }

  /// Returns null on success, or an Arabic error message.
  /// [note] is required by the UI only when [reason] is 'other'.
  Future<String?> reject({required String reason, String note = ''}) async {
    try {
      await _service.rejectApplicant(
        applicationId: applicationId,
        opportunityId: opportunity.id,
        reason: reason,
        note: note,
      );
      return null;
    } on ApplicantReviewException catch (e) {
      return e.message;
    }
  }

  /// The delivered work can be approved once, by the opportunity owner.
  bool get canApproveWork =>
      applicant?.awaitsReview(opportunity.deadline) ?? false;

  /// Returns null on success, or an Arabic error message.
  Future<String?> approveWork() async {
    try {
      await _service.approveWork(
        applicationId: applicationId,
        opportunityId: opportunity.id,
      );
      return null;
    } on ApplicantReviewException catch (e) {
      return e.message;
    }
  }
}

import '../../../services/applicant_review_service.dart';
import '../models/opportunity_applicant_model.dart';
import '../models/provider_opportunity_model.dart';

/// Which applicants the list is showing.
enum ApplicantsFilter { pending, accepted, rejected }

/// Logic for "applicants on an opportunity": loading, filtering and
/// counting. The view only displays what this exposes.
class ProviderApplicantsController {
  ProviderApplicantsController({required this.opportunity});

  final ProviderOpportunityModel opportunity;

  final ApplicantReviewService _service = ApplicantReviewService();

  List<OpportunityApplicantModel> _all = const [];
  bool _hasLoaded = false;
  bool _isLoadingNow = false;
  bool _isFromCache = false;

/// The selected chip; null = «الكل», every applicant is shown.
  ApplicantsFilter? filter;

  /// True once at least one load has succeeded. After that, a failed
  /// refresh keeps the last good list instead of wiping it.
  bool get hasLoaded => _hasLoaded;

  bool get hasAnyApplicants => _all.isNotEmpty;

  /// The filter chips appear only once someone has been rejected;
  /// before that there is nothing to filter.
  bool get hasRejected => _all.any((applicant) => applicant.isRejected);

  /// True when the shown list came from the offline cache, so a status
  /// may be out of date.
  bool get isFromCache => _isFromCache;

  /// True once someone has been accepted: the other screens use it to
  /// hide the accept/reject buttons.
  bool get isFilled =>
      opportunity.acceptedSeekerId != null ||
      _all.any((applicant) => applicant.isAccepted);

  /// Loads every applicant. Returns null on success, or an Arabic error
  /// message on failure.
  Future<String?> load() async {
    // Ignore a second request while one is still running, so two
    // responses can't race and overwrite each other.
    if (_isLoadingNow) return null;
    _isLoadingNow = true;
    try {
      final result = await _service.getApplicants(opportunity);
      _all = result.data;
      _isFromCache = result.isFromCache;
      _hasLoaded = true;
      return null;
    } on ApplicantReviewException catch (e) {
      return e.message;
    } finally {
      _isLoadingNow = false;
    }
  }

  int countFor(ApplicantsFilter value) =>
      _all.where((applicant) => _matches(applicant, value)).length;

  List<OpportunityApplicantModel> get visibleApplicants {
    final selected = filter;
    if (selected == null) return List.of(_all);
    return _all.where((applicant) => _matches(applicant, selected)).toList();
  }

  /// The highest-scoring pending applicant, used to show the
  /// "الأعلى تطابقًا" badge on exactly one card.
  String? get topMatchApplicationId {
    final pending = _all.where((applicant) => applicant.isPending).toList();
    if (pending.isEmpty) return null;
    return pending.first.applicationId;
  }

  bool _matches(OpportunityApplicantModel applicant, ApplicantsFilter value) {
    switch (value) {
      case ApplicantsFilter.pending:
        return applicant.isPending;
      case ApplicantsFilter.accepted:
        return applicant.isAccepted;
      case ApplicantsFilter.rejected:
        return applicant.isRejected;
    }
  }

  static String filterLabel(ApplicantsFilter value) {
    switch (value) {
      case ApplicantsFilter.pending:
        return 'معلّقة';
      case ApplicantsFilter.accepted:
        return 'مقبول';
      case ApplicantsFilter.rejected:
        return 'مرفوضة';
    }
  }

}

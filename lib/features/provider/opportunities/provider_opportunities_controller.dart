import '../../../services/applicant_review_service.dart';
import '../../../services/auth_service.dart';
import '../../../services/opportunity_service.dart';
import '../../../services/payment_service.dart';
import '../../../services/work_service.dart';
import '../../seeker/models/seeker_application_model.dart';
import '../../work/work_rules.dart';
import '../models/opportunity_applicant_model.dart';
import '../models/provider_opportunity_model.dart';

/// The status tabs of the opportunities list (null = «الكل»).
enum OpportunityFilter { published, inProgress, completed, ended }

class ProviderOpportunitiesController {
  final AuthService _authService = AuthService();

  final OpportunityService _opportunityService = OpportunityService();

  final WorkService _workService = WorkService();

  /// The accepted Seeker's application of each opportunity that has one
  /// (by opportunity id), read with the list: the card shows where the
  /// work is («بانتظار مراجعتك», «التعديل ١ من ٢»...).
  final Map<String, SeekerApplicationModel> applications = {};

  Future<List<ProviderOpportunityModel>> loadOpportunities() async {
    final uid = _authService.currentUser?.uid;

    if (uid == null) {
      return [];
    }

    // Payments that never became an acceptance go back to the card
    // (best effort, never blocks the list).
    await PaymentService().settleOrphanPayments();

    var list = await _opportunityService.getProviderOpportunities(uid);

    // Time-based changes (auto-approval, missed deadlines + refunds),
    // then the latest applications.
    var changed = false;
    applications.clear();
    for (final opportunity in list) {
      final applicationId = opportunity.acceptedApplicationId;
      if (applicationId == null) continue;
      final before = opportunity.status;
      final application = await _workService.settle(applicationId);
      if (application == null) continue;
      applications[opportunity.id] = application;
      if (_statusAfter(application) != before) changed = true;
    }
    if (changed) {
      list = await _opportunityService.getProviderOpportunities(uid);
    }
    return list;
  }

  static String _statusAfter(SeekerApplicationModel application) {
    switch (application.storedStage) {
      case WorkStage.approved:
        return 'completed';
      case WorkStage.failed:
        return 'expired';
      default:
        return 'inProgress';
    }
  }

  /// The work stage of [opportunity]'s accepted Seeker right now, or ''.
  String stageOf(ProviderOpportunityModel opportunity) =>
      applications[opportunity.id]?.stageAt(
        opportunityDeadline: opportunity.deadline,
      ) ??
      '';

  final ApplicantReviewService _reviewService = ApplicantReviewService();

  /// The applicant who was accepted on [opportunity], or null if none is
  /// found. The opportunity only keeps `acceptedSeekerId`, so the
  /// applicants are read once to find the accepted application. Throws
  /// ApplicantReviewException (Arabic message) when the read fails.
  Future<OpportunityApplicantModel?> loadAcceptedApplicant(
    ProviderOpportunityModel opportunity,
  ) async {
    final result = await _reviewService.getApplicants(opportunity);
    for (final applicant in result.data) {
      if (applicant.isAccepted) return applicant;
    }
    return null;
  }

  static String filterLabel(OpportunityFilter filter) {
    switch (filter) {
      case OpportunityFilter.published:
        return 'منشورة';
      case OpportunityFilter.inProgress:
        return 'قيد التنفيذ';
      case OpportunityFilter.completed:
        return 'مكتملة';
      case OpportunityFilter.ended:
        return 'منتهية';
    }
  }

  /// The tab an opportunity with [status] belongs to (null for a draft).
  OpportunityFilter? filterForStatus(String status) {
    switch (status) {
      case 'published':
        return OpportunityFilter.published;
      case 'inProgress':
        return OpportunityFilter.inProgress;
      case 'completed':
        return OpportunityFilter.completed;
      case 'expired':
        return OpportunityFilter.ended;
      default:
        return null;
    }
  }

  /// The tab of [opportunity] as it is now: a published one whose
  /// deadline passed with nobody accepted, or an accepted one whose
  /// deadline passed with nothing delivered, is «منتهية».
  OpportunityFilter? filterFor(ProviderOpportunityModel opportunity) {
    if (opportunity.expiredUnfilled) return OpportunityFilter.ended;
    final stage = stageOf(opportunity);
    if (stage == WorkStage.failed) return OpportunityFilter.ended;
    if (stage == WorkStage.approved) return OpportunityFilter.completed;
    return filterForStatus(opportunity.status);
  }

  /// The opportunities of the selected tab whose title contains [query].
  List<ProviderOpportunityModel> applyFilter(
    List<ProviderOpportunityModel> all, {
    OpportunityFilter? filter,
    String query = '',
  }) {
    final text = query.trim().toLowerCase();

    return all.where((opportunity) {
      if (filter != null && filterFor(opportunity) != filter) {
        return false;
      }
      if (text.isEmpty) return true;
      // A title matches when it, or any word in it, starts with what was
      // typed (not just when the letters appear somewhere inside).
      final title = opportunity.title.toLowerCase();
      return title.startsWith(text) || title.contains(' $text');
    }).toList();
  }
}

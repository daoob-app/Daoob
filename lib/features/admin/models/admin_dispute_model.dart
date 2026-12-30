import '../../provider/models/provider_opportunity_model.dart';
import '../../seeker/models/seeker_application_model.dart';
import '../../work/work_rules.dart';
import '../../work/work_submission_model.dart';

/// One Seeker's dispute of a revision request, as the Admin sees it:
/// the application (which carries the dispute fields), the opportunity
/// as it was published (the "brief" the request is compared with), and
/// the names of both sides.
///
/// The dispute itself lives on `applications/{id}` (disputeStatus,
/// disputeReason, ...); nothing is copied anywhere else.
class AdminDisputeModel {
  const AdminDisputeModel({
    required this.application,
    required this.opportunity,
    this.seekerName = '',
    this.providerName = '',
    this.latestSubmission,
  });

  final SeekerApplicationModel application;

  /// Null if the opportunity was deleted.
  final ProviderOpportunityModel? opportunity;

  final String seekerName;
  final String providerName;

  /// The version the request was about (the review screen only).
  final WorkSubmission? latestSubmission;

  String get applicationId => application.id;
  String get status => application.disputeStatus;
  bool get isOpen => application.isDisputeOpen;

  String get title =>
      opportunity?.title.trim().isNotEmpty == true
          ? opportunity!.title
          : 'فرصة محذوفة';

  /// The request as it was disputed (falls back to the current one for
  /// a dispute saved before the copy existed).
  String get disputedRequest => application.disputeRevisionNote.isNotEmpty
      ? application.disputeRevisionNote
      : application.revisionNote;

  /// What the Seeker gets back if the dispute is rejected.
  Duration get timeLeftWhenOpened =>
      Duration(seconds: application.disputeSecondsLeft);

  /// Newest first; open disputes before decided ones.
  int compareTo(AdminDisputeModel other) {
    if (isOpen != other.isOpen) return isOpen ? -1 : 1;
    final a = application.disputeOpenedAt ?? DateTime(2000);
    final b = other.application.disputeOpenedAt ?? DateTime(2000);
    return b.compareTo(a);
  }

  /// All the stored values a dispute can have (the list query).
  static const List<String> storedStatuses = [
    DisputeStatus.open,
    DisputeStatus.upheld,
    DisputeStatus.rejected,
  ];
}

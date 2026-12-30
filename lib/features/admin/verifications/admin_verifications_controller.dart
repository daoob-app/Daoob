import '../../../services/admin_service.dart';
import '../../../services/admin_verification_service.dart';
import '../models/admin_provider_verification_model.dart';

/// Which verification status the list is showing (R95). [all] shows
/// every request whose status is pending, approved or rejected; it is
/// listed first so it sits on the far right of the RTL filter bar.
enum AdminVerificationFilter { all, pending, approved, rejected }

/// Logic for the Admin's verification requests list (R87, R95):
/// loading Company and Expert Providers and filtering them by status.
/// The view only displays what this exposes.
class AdminVerificationsController {
  final AdminVerificationService _service = AdminVerificationService();

  List<AdminProviderVerificationModel> _requests = const [];
  bool _hasLoaded = false;
  bool _isLoadingNow = false;
  bool _isFromCache = false;

  /// Opens on Pending: that is the Admin's waiting work (R87).
  AdminVerificationFilter statusFilter = AdminVerificationFilter.pending;

  /// True once at least one load has succeeded. After that, a failed
  /// refresh keeps showing the last good list.
  bool get hasLoaded => _hasLoaded;

  /// True when the shown list came from the offline cache.
  bool get isFromCache => _isFromCache;

  /// Loads every Company/Expert request. Returns null on success, or an
  /// Arabic error message on failure (the previous list is kept).
  Future<String?> loadRequests() async {
    if (_isLoadingNow) return null;
    _isLoadingNow = true;
    try {
      final result = await _service.getVerificationRequests();
      _requests = result.data;
      _isFromCache = result.isFromCache;
      _hasLoaded = true;
      return null;
    } on AdminDataException catch (e) {
      return e.message;
    } finally {
      _isLoadingNow = false;
    }
  }

  /// Requests matching the selected filter.
  List<AdminProviderVerificationModel> get visibleRequests => _requests
      .where((request) => _matches(request, statusFilter))
      .toList();

  /// How many requests each filter would show.
  int countFor(AdminVerificationFilter filter) =>
      _requests.where((request) => _matches(request, filter)).length;

  /// "الكل" = any of the three real statuses; the others match their own
  /// stored value exactly (unchanged).
  static bool _matches(
    AdminProviderVerificationModel request,
    AdminVerificationFilter filter,
  ) {
    final status = statusValue(filter);
    if (status == null) {
      return const [
        AdminProviderVerificationModel.statusPending,
        AdminProviderVerificationModel.statusApproved,
        AdminProviderVerificationModel.statusRejected,
      ].contains(request.verificationStatus);
    }
    return request.verificationStatus == status;
  }

  /// The verificationStatus value stored for each filter (null for
  /// [AdminVerificationFilter.all], which is not a stored status).
  static String? statusValue(AdminVerificationFilter filter) {
    switch (filter) {
      case AdminVerificationFilter.all:
        return null;
      case AdminVerificationFilter.pending:
        return AdminProviderVerificationModel.statusPending;
      case AdminVerificationFilter.approved:
        return AdminProviderVerificationModel.statusApproved;
      case AdminVerificationFilter.rejected:
        return AdminProviderVerificationModel.statusRejected;
    }
  }
}

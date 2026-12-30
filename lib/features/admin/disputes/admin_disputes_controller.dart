import '../../../services/admin_dispute_service.dart';
import '../../../services/admin_service.dart';
import '../../work/work_rules.dart';
import '../models/admin_dispute_model.dart';

/// Which disputes the list is showing. [all] is listed first so it sits
/// on the far right of the RTL filter bar (same as the verifications).
enum AdminDisputeFilter { all, open, upheld, rejected }

/// Logic for the Admin's «الاعتراضات» list: loading every dispute and
/// filtering it by status. The view only displays what this exposes.
class AdminDisputesController {
  final AdminDisputeService _service = AdminDisputeService();

  List<AdminDisputeModel> _disputes = const [];
  bool _hasLoaded = false;
  bool _isLoadingNow = false;
  bool _isFromCache = false;

  /// Opens on the open disputes: that is the Admin's waiting work.
  AdminDisputeFilter statusFilter = AdminDisputeFilter.open;

  /// True once at least one load has succeeded. After that, a failed
  /// refresh keeps showing the last good list.
  bool get hasLoaded => _hasLoaded;

  /// True when the shown list came from the offline cache.
  bool get isFromCache => _isFromCache;

  /// Loads every dispute. Returns null on success, or an Arabic error
  /// message on failure (the previous list is kept).
  Future<String?> loadDisputes() async {
    if (_isLoadingNow) return null;
    _isLoadingNow = true;
    try {
      final result = await _service.getDisputes();
      _disputes = result.data;
      _isFromCache = result.isFromCache;
      _hasLoaded = true;
      return null;
    } on AdminDataException catch (e) {
      return e.message;
    } finally {
      _isLoadingNow = false;
    }
  }

  /// Disputes matching the selected filter.
  List<AdminDisputeModel> get visibleDisputes =>
      _disputes.where((d) => _matches(d, statusFilter)).toList();

  /// How many disputes each filter would show.
  int countFor(AdminDisputeFilter filter) =>
      _disputes.where((d) => _matches(d, filter)).length;

  static bool _matches(AdminDisputeModel dispute, AdminDisputeFilter filter) {
    final status = statusValue(filter);
    return status == null || dispute.status == status;
  }

  /// The disputeStatus value stored for each filter (null for
  /// [AdminDisputeFilter.all], which is not a stored status).
  static String? statusValue(AdminDisputeFilter filter) {
    switch (filter) {
      case AdminDisputeFilter.all:
        return null;
      case AdminDisputeFilter.open:
        return DisputeStatus.open;
      case AdminDisputeFilter.upheld:
        return DisputeStatus.upheld;
      case AdminDisputeFilter.rejected:
        return DisputeStatus.rejected;
    }
  }
}

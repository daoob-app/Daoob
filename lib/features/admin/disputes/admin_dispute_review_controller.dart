import '../../../services/admin_dispute_service.dart';
import '../../../services/admin_service.dart';
import '../models/admin_dispute_model.dart';

/// Logic for reviewing one dispute: the opportunity as published, the
/// revision request, the Seeker's reason, the delivered version, and the
/// accept / reject decision.
class AdminDisputeReviewController {
  AdminDisputeReviewController({required this.applicationId});

  final String applicationId;

  final AdminDisputeService _service = AdminDisputeService();

  AdminDisputeModel? dispute;
  bool isFromCache = false;
  bool notFound = false;

  /// True after at least one decision was saved (or attempted), so the
  /// list knows to reload when the Admin goes back.
  bool hasChanges = false;

  bool _isLoadingNow = false;
  bool _isDecidingNow = false;

  bool get isDeciding => _isDecidingNow;

  /// Loads the latest data. Returns null on success, or an Arabic error
  /// message on failure.
  Future<String?> load() async {
    if (_isLoadingNow) return null;
    _isLoadingNow = true;
    try {
      final result = await _service.getDispute(applicationId);
      dispute = result.data;
      isFromCache = result.isFromCache;
      notFound = result.data == null;
      return null;
    } on AdminDataException catch (e) {
      return e.message;
    } finally {
      _isLoadingNow = false;
    }
  }

  /// Accepts ([uphold] true) or rejects the dispute with the Admin's
  /// [note]. Returns null on success, or an Arabic message explaining why
  /// nothing was saved. Always reloads afterwards so the screen shows
  /// what is really stored.
  Future<String?> decide({required bool uphold, required String note}) async {
    if (dispute == null || _isDecidingNow) return null;
    _isDecidingNow = true;

    String? message;
    try {
      final outcome = uphold
          ? await _service.upholdDispute(applicationId: applicationId, note: note)
          : await _service.rejectDispute(applicationId: applicationId, note: note);
      message = AdminDisputeMessages.forOutcome(outcome);
      if (outcome == AdminDisputeOutcome.updated) hasChanges = true;
    } on AdminDataException catch (e) {
      message = e.message;
    } finally {
      _isDecidingNow = false;
    }

    // Re-read either way: a timed-out write may still have reached the
    // server, and a conflict shows what another Admin decided.
    final reloadError = await load();
    if (message == null && reloadError != null) {
      return 'تم حفظ القرار، لكن تعذر تحديث الصفحة. يرجى السحب للأسفل للتحديث.';
    }
    if (message != null) hasChanges = true;
    return message;
  }
}

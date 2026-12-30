import 'dart:typed_data';

import '../../../services/admin_service.dart';
import '../../../services/admin_verification_service.dart';
import '../../../services/expertise_field_service.dart';
import '../models/admin_provider_verification_model.dart';

/// Logic for reviewing one Provider's verification request:
/// background (R88), the submitted document (R89 / R92) and the
/// approve / reject decision (R90 / R91 / R93 / R94).
class AdminVerificationReviewController {
  AdminVerificationReviewController({required this.uid});

  final String uid;

  final AdminVerificationService _service = AdminVerificationService();
  final ExpertiseFieldService _expertiseFieldService = ExpertiseFieldService();

  AdminProviderVerificationModel? request;

  /// The document decoded once per load (decoding a ~700 KB image on
  /// every rebuild would be wasteful). Null when missing or invalid.
  Uint8List? documentBytes;

  /// Arabic names of the Provider's expertise fields.
  List<String> fieldNames = const [];

  bool isFromCache = false;
  bool notFound = false;

  /// True after at least one decision was saved, so the list knows to
  /// reload when the Admin goes back.
  bool hasChanges = false;

  bool _isLoadingNow = false;
  bool _isDecidingNow = false;

  bool get isDeciding => _isDecidingNow;

  /// Loads the latest data for this request. Returns null on success,
  /// or an Arabic error message on failure.
  Future<String?> load() async {
    if (_isLoadingNow) return null;
    _isLoadingNow = true;
    try {
      final result = await _service.getVerificationRequest(uid);
      final loaded = result.data;
      request = loaded;
      isFromCache = result.isFromCache;
      notFound = loaded == null;
      documentBytes = loaded?.decodeDocument();
      fieldNames = loaded == null
          ? const []
          : await _resolveFieldNames(loaded.fieldIds);
      return null;
    } on AdminDataException catch (e) {
      return e.message;
    } finally {
      _isLoadingNow = false;
    }
  }

  /// Ids -> Arabic names through the shared ExpertiseFieldService. If
  /// that lookup fails the ids are shown as they are, so the screen
  /// still opens.
  Future<List<String>> _resolveFieldNames(List<String> ids) async {
    if (ids.isEmpty) return const [];
    try {
      return await _expertiseFieldService.namesForIds(ids);
    } catch (_) {
      return ids;
    }
  }

  /// Approves ([approve] true) or rejects the request, using the action
  /// that matches the Provider's type: CR for a Company, credentials for
  /// an Expert. Returns null on success, or an Arabic message
  /// explaining why nothing was saved. Always reloads afterwards so the
  /// screen shows the real stored status.
  Future<String?> decide({required bool approve}) async {
    final current = request;
    if (current == null || _isDecidingNow) return null;
    _isDecidingNow = true;

    String? message;
    try {
      final AdminVerificationOutcome outcome;
      if (current.isCompany) {
        outcome = approve
            ? await _service.approveCompany(uid)
            : await _service.rejectCompany(uid);
      } else if (current.isExpert) {
        outcome = approve
            ? await _service.approveExpert(uid)
            : await _service.rejectExpert(uid);
      } else {
        outcome = AdminVerificationOutcome.typeMismatch;
      }
      message = _messageFor(outcome);
      if (outcome == AdminVerificationOutcome.updated) hasChanges = true;
    } on AdminDataException catch (e) {
      message = e.message;
    } finally {
      _isDecidingNow = false;
    }

    // Re-read either way: after a success the new status shows; after a
    // conflict or an error the Admin sees what is really stored (a
    // timed-out write may still have reached the server).
    final reloadError = await load();
    if (message == null && reloadError != null) {
      return 'تم حفظ القرار، لكن تعذر تحديث الصفحة. يرجى السحب للأسفل للتحديث.';
    }
    if (message != null) hasChanges = true;
    return message;
  }

  static String? _messageFor(AdminVerificationOutcome outcome) {
    switch (outcome) {
      case AdminVerificationOutcome.updated:
        return null;
      case AdminVerificationOutcome.alreadyDecided:
        return 'تمت مراجعة هذا الطلب مسبقًا، ولم يتم تغيير حالته.';
      case AdminVerificationOutcome.notFound:
        return 'لم يعد هذا الحساب موجودًا.';
      case AdminVerificationOutcome.typeMismatch:
        return 'تغيّر نوع هذا الحساب، لذلك لم يتم حفظ القرار.';
      case AdminVerificationOutcome.missingDocument:
        return 'لا يمكن اعتماد الطلب بدون مستند مرفوع.';
    }
  }
}

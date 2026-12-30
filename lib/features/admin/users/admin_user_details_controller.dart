import '../../../services/admin_service.dart';
import '../models/admin_user_model.dart';

/// Logic for the Admin's view of a single account.
class AdminUserDetailsController {
  AdminUserDetailsController({required this.uid, this.roleHint});

  final String uid;

  /// The role the list already knew, passed along in case the account's
  /// users/{uid} entry is missing it.
  final String? roleHint;

  final AdminService _adminService = AdminService();

  AdminUserModel? user;

  /// True when the shown account came from the offline cache.
  bool isFromCache = false;

  bool _isLoadingNow = false;

  /// True when the account no longer exists (e.g. deleted after the
  /// list was loaded).
  bool notFound = false;

  /// Loads the latest data for this account. Returns null on success,
  /// or an Arabic error message on failure.
  Future<String?> loadUser() async {
    if (_isLoadingNow) return null;
    _isLoadingNow = true;
    try {
      final result = await _adminService.getUserDetails(
        uid,
        roleHint: roleHint,
      );
      user = result.data;
      isFromCache = result.isFromCache;
      notFound = result.data == null;
      return null;
    } on AdminDataException catch (e) {
      return e.message;
    } finally {
      _isLoadingNow = false;
    }
  }

  // ---------------------------------------------------------------
  // Suspension
  // ---------------------------------------------------------------

  /// True while a suspend / unsuspend request is running. Further taps
  /// are ignored until it ends, so the action is never sent twice.
  bool isChangingStatus = false;

  /// The reason the Admin typed, or an Arabic error when it can't be
  /// used (empty, only spaces, or too long).
  static String? validateReason(String reason) {
    final text = reason.trim();
    if (text.isEmpty) return 'يرجى كتابة سبب الإيقاف';
    if (text.length > AdminService.maxSuspensionReasonLength) {
      return 'السبب أطول من ${AdminService.maxSuspensionReasonLength} حرف';
    }
    return null;
  }

  /// Suspends the account with [reason], then re-reads it so the screen
  /// shows exactly what was saved. Returns null on success, or an Arabic
  /// error message.
  Future<String?> suspend(String reason) {
    final error = validateReason(reason);
    if (error != null) return Future.value(error);
    return _changeStatus(
      () => _adminService.suspendUser(uid: uid, reason: reason),
    );
  }

  /// Lifts the Admin suspension, then re-reads the account. Returns null
  /// on success, or an Arabic error message.
  Future<String?> unsuspend() {
    return _changeStatus(() => _adminService.unsuspendUser(uid));
  }

  Future<String?> _changeStatus(Future<void> Function() action) async {
    if (isChangingStatus) return 'جارٍ تنفيذ الطلب السابق، يرجى الانتظار';
    isChangingStatus = true;
    try {
      await action();
      return null;
    } on AdminDataException catch (e) {
      return e.message;
    } finally {
      isChangingStatus = false;
      // Success or not, show the account as it really is now (e.g. it
      // was already suspended by another Admin).
      await loadUser();
    }
  }
}

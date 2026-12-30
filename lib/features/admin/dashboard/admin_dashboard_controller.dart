import '../../../services/admin_service.dart';
import '../../auth/logout/logout_controller.dart';
import '../models/admin_dashboard_stats.dart';

/// Logic for the Admin Dashboard: loading and refreshing the four
/// numbers. The view only displays what this exposes.
class AdminDashboardController {
  final AdminService _adminService = AdminService();
  final LogoutController _logoutController = LogoutController();

  AdminDashboardStats? _stats;
  bool _isLoadingNow = false;
  bool _isFromCache = false;

  /// The last numbers that loaded successfully, or null if none have
  /// loaded yet. A failed refresh keeps the previous numbers.
  AdminDashboardStats? get stats => _stats;

  /// True once at least one load has succeeded.
  bool get hasLoaded => _stats != null;

  /// True when the shown numbers came from the offline cache, so they
  /// may be out of date.
  bool get isFromCache => _isFromCache;

  /// Loads the Dashboard numbers. Returns null on success, or an Arabic
  /// error message on failure (the previous numbers, if any, are kept).
  Future<String?> loadStats() async {
    // Ignore a second request while one is still running (e.g. the
    // Admin pulls to refresh twice), so two responses can't race.
    if (_isLoadingNow) return null;
    _isLoadingNow = true;
    try {
      final result = await _adminService.getDashboardStats();
      _stats = result.data;
      _isFromCache = result.isFromCache;
      return null;
    } on AdminDataException catch (e) {
      return e.message;
    } finally {
      _isLoadingNow = false;
    }
  }

  /// Returns true on success.
  Future<bool> logout() async {
    try {
      await _logoutController.logout();
      return true;
    } catch (_) {
      return false;
    }
  }
}

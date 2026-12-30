import '../../../services/admin_service.dart';
import '../../auth/logout/logout_controller.dart';
import '../models/admin_user_model.dart';

/// Which users the list is currently showing.
enum AdminRoleFilter { all, seekers, providers }

/// Logic for the Admin's "all registered users" list: loading,
/// searching and filtering. The view only displays what this exposes.
class AdminUsersListController {
  final AdminService _adminService = AdminService();
  final LogoutController _logoutController = LogoutController();

  List<AdminUserModel> _allUsers = const [];
  bool _hasLoaded = false;
  bool _isLoadingNow = false;
  bool _isFromCache = false;

  String searchQuery = '';
  AdminRoleFilter roleFilter = AdminRoleFilter.all;

  /// True once at least one load has succeeded. After that, a failed
  /// refresh keeps showing the last good list instead of wiping it.
  bool get hasLoaded => _hasLoaded;

  bool get hasAnyUsers => _allUsers.isNotEmpty;

  /// True when the shown list came from the offline cache, so it may
  /// be out of date.
  bool get isFromCache => _isFromCache;

  bool get isFiltering =>
      searchQuery.trim().isNotEmpty || roleFilter != AdminRoleFilter.all;

  /// Loads every user. Returns null on success, or an Arabic error
  /// message on failure (the previous list, if any, is kept).
  Future<String?> loadUsers() async {
    // Ignore a second request while one is still running (e.g. the
    // Admin pulls to refresh twice), so two responses can't race and
    // overwrite each other.
    if (_isLoadingNow) return null;
    _isLoadingNow = true;
    try {
      final result = await _adminService.getAllUsers();
      // Only approved Providers belong on the Users page; pending and
      // rejected ones are handled in the Verifications tab. Filtering
      // here means tabs, counts, chips and search all agree.
      _allUsers = result.data.where(_isListed).toList();
      _isFromCache = result.isFromCache;
      _hasLoaded = true;
      return null;
    } on AdminDataException catch (e) {
      return e.message;
    } finally {
      _isLoadingNow = false;
    }
  }

  /// How many users each filter chip would show (ignores the search
  /// text, so the counts stay stable while typing).
  int countFor(AdminRoleFilter filter) =>
      _allUsers.where((user) => _matchesRole(user, filter)).length;

  /// Users matching the current role filter AND search text.
  List<AdminUserModel> get visibleUsers {
    final query = normalizeForSearch(searchQuery);
    return _allUsers.where((user) {
      if (!_matchesRole(user, roleFilter)) return false;
      if (query.isEmpty) return true;
      return normalizeForSearch(user.fullName).contains(query) ||
          normalizeForSearch(user.email).contains(query) ||
          user.phone.contains(query);
    }).toList();
  }

  void clearFilters() {
    searchQuery = '';
    roleFilter = AdminRoleFilter.all;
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

  /// Whether a loaded account is shown on the Users page.
  ///
  /// Seekers (and any non-Provider account) are always shown, exactly
  /// as before. A Provider -- Company, Expert or Normal Person -- is
  /// shown only when its providers/{uid}.verificationStatus is exactly
  /// 'approved'. Pending, rejected, missing/empty or unknown values are
  /// hidden (AdminUserModel keeps the raw stored value, '' when missing,
  /// so nothing is treated as approved by default). Nothing is deleted
  /// or changed in Firestore.
  /// The rule itself lives in AdminUserModel.isVisibleOnUsersPage so the
  /// Dashboard counts exactly the same accounts.
  static bool _isListed(AdminUserModel user) => user.isVisibleOnUsersPage;

  bool _matchesRole(AdminUserModel user, AdminRoleFilter filter) {
    switch (filter) {
      case AdminRoleFilter.all:
        return true;
      case AdminRoleFilter.seekers:
        return user.isSeeker;
      case AdminRoleFilter.providers:
        return user.isProvider;
    }
  }

  /// Makes Arabic search forgiving: "احمد" finds "أحمد", "فاطمه" finds
  /// "فاطمة", and diacritics/extra spaces are ignored. Also lowercases
  /// so email search is case-insensitive.
  static String normalizeForSearch(String input) {
    return input
        .trim()
        .toLowerCase()
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
  }
}

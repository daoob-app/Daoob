/// The numbers shown on the Admin Dashboard.
///
/// The user numbers are counted from the same accounts the Admin Users
/// page shows (AdminUserModel.isVisibleOnUsersPage: Seekers plus
/// approved Providers, admins excluded), so the Dashboard and the Users
/// page always agree. See AdminService.getDashboardStats.
///
/// [pendingVerifications] is separate: a server count of `providers`
/// whose verificationStatus is 'pending'.
class AdminDashboardStats {
  const AdminDashboardStats({
    required this.totalUsers,
    required this.seekers,
    required this.providers,
    required this.pendingVerifications,
    required this.companyProviders,
    required this.individualProviders,
    required this.expertProviders,
  });

  /// Every account shown on the Admin Users page ("الكل" tab, no
  /// search): Seekers plus approved Providers.
  final int totalUsers;

  /// Seekers shown on the Admin Users page.
  final int seekers;

  /// Approved Providers shown on the Admin Users page.
  final int providers;

  /// Documents in `providers` whose verificationStatus is 'pending'.
  final int pendingVerifications;

  /// Approved Providers whose identityType is 'company'.
  final int companyProviders;

  /// Approved Providers whose identityType is 'normalPerson'.
  final int individualProviders;

  /// Approved Providers whose identityType is 'expert'.
  final int expertProviders;
}

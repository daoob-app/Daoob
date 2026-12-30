import 'package:cloud_firestore/cloud_firestore.dart';

/// Read-only snapshot of one registered user, as the Admin sees it.
///
/// Built by merging two Firestore documents:
///   - users/{uid}               -> role, accountStatus,
///                                  suspensionReason
///   - seekers/{uid} or
///     providers/{uid}           -> the full profile (name, phone,
///                                  avatar, provider-only fields)
///
/// Every field is parsed defensively (missing or wrongly-typed values
/// become '' instead of crashing), because the Admin screens must keep
/// working even when one account's data is incomplete -- e.g. an older
/// test account, or a signup that was interrupted halfway.
class AdminUserModel {
  // Roles (same values already written by SeekerService/ProviderService).
  static const String roleSeeker = 'seeker';
  static const String roleProvider = 'provider';
  static const String roleAdmin = 'admin';

  // Account status values. Accounts created before this field existed
  // have no value at all, and are treated as active.
  static const String statusActive = 'active';
  static const String statusSuspended = 'suspended';

  final String uid;
  final String firstName;
  final String lastName;
  final String email;
  final String role;
  final String accountStatus;

  /// Why the account was suspended ('' when active). Written together
  /// with accountStatus by AdminService.suspendUser, in one write.
  final String suspensionReason;

  /// When an Admin suspended the account (null when active, or for
  /// accounts suspended before this field existed).
  final DateTime? suspendedAt;

  /// False when there is no users/{uid} entry at all (a signup that was
  /// interrupted before it). Such an account has nothing to suspend: the
  /// status lives in users/{uid}.
  final bool hasAccountRecord;
  final String phone;
  final String avatarAsset;

  /// Provider only: company / normalPerson / expert ('' for Seekers).
  final String identityType;

  /// Provider only: pending / approved / rejected ('' for Seekers).
  final String verificationStatus;

  /// Provider only. Company: name and CR number. Expert: field, years and
  /// whether a certificate was uploaded. '' / 0 / false when not set.
  final String companyName;
  final String commercialRegistrationNumber;
  final String expertiseField;
  final int experienceYears;
  final bool hasCertificate;

  /// False when the users/{uid} entry exists but the matching
  /// seekers/providers profile could not be found.
  final bool hasProfile;

  const AdminUserModel({
    required this.uid,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.role,
    required this.accountStatus,
    this.suspensionReason = '',
    this.suspendedAt,
    this.hasAccountRecord = true,
    this.phone = '',
    this.avatarAsset = '',
    this.identityType = '',
    this.verificationStatus = '',
    this.companyName = '',
    this.commercialRegistrationNumber = '',
    this.expertiseField = '',
    this.experienceYears = 0,
    this.hasCertificate = false,
    this.hasProfile = false,
  });

  String get fullName => '$firstName $lastName'.trim();

  bool get isSeeker => role == roleSeeker;
  bool get isProvider => role == roleProvider;
  bool get isAdmin => role == roleAdmin;
  bool get isSuspended => accountStatus == statusSuspended;

  /// Whether the Admin can suspend / unsuspend this account: a Seeker or
  /// Provider with a users/{uid} entry. Admin accounts never.
  bool get canChangeSuspension =>
      hasAccountRecord && (isSeeker || isProvider);

  /// Whether this account is shown on the Admin Users page AND counted
  /// in the Dashboard's user statistics -- one rule for both, so the two
  /// screens always agree.
  ///
  /// Non-Provider accounts (Seekers) are always included, as before. A
  /// Provider -- Company, Expert or Normal Person -- is included only
  /// when its stored verificationStatus is exactly 'approved'. Pending,
  /// rejected, missing ('') or unknown values are excluded; nothing is
  /// treated as approved by default. Pending requests are handled in the
  /// Verifications tab instead.
  bool get isVisibleOnUsersPage =>
      !isProvider || verificationStatus == 'approved';

  /// Used to sort the users list; accounts without a name fall back to
  /// their email so they still end up in a predictable place.
  String get sortKey => fullName.isNotEmpty ? fullName : email;

  /// [userData] is users/{uid}, [profileData] is seekers/{uid} or
  /// providers/{uid}. Either one may be null. [roleHint] is used only
  /// when users/{uid} has no role (so we still know which profile
  /// collection the person belongs to).
  factory AdminUserModel.fromDocuments({
    required String uid,
    Map<String, dynamic>? userData,
    Map<String, dynamic>? profileData,
    String? roleHint,
  }) {
    final user = userData ?? const <String, dynamic>{};
    final profile = profileData ?? const <String, dynamic>{};

    // The profile is the source of truth for personal details; the
    // users entry is only a fallback.
    String pick(String key) {
      final fromProfile = readString(profile, key);
      return fromProfile.isNotEmpty ? fromProfile : readString(user, key);
    }

    final role = readString(user, 'role');
    final status = readString(user, 'accountStatus');
    final fields = profile['fieldsOfExpertise'];
    final expertiseField = fields is List && fields.isNotEmpty
        ? fields.first.toString().trim()
        : readString(profile, 'fieldOfExpertise');
    final experience = profile['experience'];
    return AdminUserModel(
      uid: uid,
      firstName: pick('firstName'),
      lastName: pick('lastName'),
      email: pick('email'),
      role: role.isNotEmpty ? role : (roleHint ?? ''),
      accountStatus: status.isNotEmpty ? status : statusActive,
      suspensionReason: readString(user, 'suspensionReason'),
      suspendedAt: _readTime(user, 'suspendedAt'),
      hasAccountRecord: userData != null,
      phone: readString(profile, 'phone'),
      avatarAsset: readString(profile, 'avatarAsset'),
      identityType: readString(profile, 'identityType'),
      verificationStatus: readString(profile, 'verificationStatus'),
      companyName: readString(profile, 'companyName'),
      commercialRegistrationNumber: readString(
        profile,
        'commercialRegistrationNumber',
      ),
      expertiseField: expertiseField,
      experienceYears: experience is num ? experience.toInt() : 0,
      hasCertificate: readString(
        profile,
        'verificationDocumentBase64',
      ).isNotEmpty,
      hasProfile: profileData != null,
    );
  }

  /// Returns the value at [key] as a trimmed String, or '' if it is
  /// missing or not a String.
  static String readString(Map<String, dynamic> map, String key) {
    final value = map[key];
    return value is String ? value.trim() : '';
  }

  /// Returns the Timestamp at [key] as a DateTime, or null.
  static DateTime? _readTime(Map<String, dynamic> map, String key) {
    final value = map[key];
    return value is Timestamp ? value.toDate() : null;
  }
}

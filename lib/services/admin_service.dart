import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../features/admin/models/admin_dashboard_stats.dart';
import '../features/admin/models/admin_user_model.dart';

/// The result of one read: the data, plus whether Firestore served it
/// from the offline cache instead of the server (i.e. it may be out of
/// date). The Admin screens warn about that instead of quietly showing
/// stale numbers.
class AdminReadResult<T> {
  const AdminReadResult(this.data, {this.isFromCache = false});

  final T data;
  final bool isFromCache;
}

/// Thrown by AdminService with a ready-to-show Arabic message, so
/// controllers never need to know about Firebase error types.
class AdminDataException implements Exception {
  const AdminDataException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Everything the Admin screens read from Firestore goes through here.
class AdminService {
  /// Firestore can hang for a long time on a bad connection instead of
  /// failing, so every request gets a hard limit.
  static const Duration _timeout = Duration(seconds: 15);

  final CollectionReference<Map<String, dynamic>> _users = FirebaseFirestore
      .instance
      .collection('users');
  final CollectionReference<Map<String, dynamic>> _seekers = FirebaseFirestore
      .instance
      .collection('seekers');
  final CollectionReference<Map<String, dynamic>> _providers = FirebaseFirestore
      .instance
      .collection('providers');

  // ---------------------------------------------------------------
  // Users list + account details
  // ---------------------------------------------------------------

  /// All registered (non-admin) users, sorted by name.
  ///
  /// Reads the three collections in parallel and merges them by uid:
  ///   users      -> role + accountStatus (+ suspensionReason)
  ///   seekers    -> Seeker profiles (name, email, phone, avatar)
  ///   providers  -> Provider profiles (+ identity/verification)
  /// Names stay in ONE place (the profile) -- nothing is duplicated
  /// into users, so they can never go out of sync.
  ///
  /// Someone with a profile but no users entry (a signup interrupted
  /// between the two writes) is still listed, with the role taken from
  /// the collection they were found in, so the Admin can see them.
  ///
  /// NOTE: providers documents also contain the Base64 verification
  /// document (up to ~900 KB each), so this read grows with the number
  /// of Providers. Fine at project scale; if it ever gets slow, move
  /// the document into its own collection (e.g.
  /// verificationDocuments/{uid}) that only the review screen reads.
  Future<AdminReadResult<List<AdminUserModel>>> getAllUsers() {
    return _guard(() async {
      final results = await Future.wait([
        _users.get().timeout(_timeout),
        _seekers.get().timeout(_timeout),
        _providers.get().timeout(_timeout),
      ]);
      final userDocs = results[0].docs;
      final seekerDocs = results[1].docs;
      final providerDocs = results[2].docs;

      final usersByUid = {for (final doc in userDocs) doc.id: doc.data()};

      // uid -> (profile data, role implied by its collection)
      final profilesByUid = <String, _Profile>{
        for (final doc in seekerDocs)
          doc.id: _Profile(doc.data(), AdminUserModel.roleSeeker),
        for (final doc in providerDocs)
          doc.id: _Profile(doc.data(), AdminUserModel.roleProvider),
      };

      final allUids = {...usersByUid.keys, ...profilesByUid.keys};

      final users = <AdminUserModel>[];
      for (final uid in allUids) {
        final profile = profilesByUid[uid];
        final user = AdminUserModel.fromDocuments(
          uid: uid,
          userData: usersByUid[uid],
          profileData: profile?.data,
          roleHint: profile?.role,
        );
        if (!user.isAdmin) users.add(user);
      }

      users.sort((a, b) => a.sortKey.compareTo(b.sortKey));

      final isFromCache = results.any(
        (snapshot) => snapshot.metadata.isFromCache,
      );
      return AdminReadResult(users, isFromCache: isFromCache);
    });
  }

  /// One user's full account, read fresh from Firestore (so the Admin
  /// never acts on stale data). Returns null if the account no longer
  /// exists at all.
  ///
  /// [roleHint] is the role the list already knew about, used only if
  /// users/{uid} is missing its role.
  Future<AdminReadResult<AdminUserModel?>> getUserDetails(
    String uid, {
    String? roleHint,
  }) {
    return _guard(() async {
      final userDoc = await _users.doc(uid).get().timeout(_timeout);
      final userData = userDoc.data();
      var isFromCache = userDoc.metadata.isFromCache;

      final storedRole = userData == null
          ? ''
          : AdminUserModel.readString(userData, 'role');
      final role = storedRole.isNotEmpty ? storedRole : (roleHint ?? '');

      final profileDoc = await _readProfileDoc(uid, role);
      final profile = profileDoc?.data();
      if (profileDoc != null && profileDoc.metadata.isFromCache) {
        isFromCache = true;
      }

      if (userData == null && profile == null) {
        return AdminReadResult(null, isFromCache: isFromCache);
      }

      return AdminReadResult(
        AdminUserModel.fromDocuments(
          uid: uid,
          userData: userData,
          profileData: profile,
          roleHint: roleHint,
        ),
        isFromCache: isFromCache,
      );
    });
  }

  // ---------------------------------------------------------------
  // Account suspension (Admin only)
  // ---------------------------------------------------------------

  /// Longest suspension reason the Admin can write.
  static const int maxSuspensionReasonLength = 500;

  /// Suspends [uid] for violating the Daoob User Agreement.
  ///
  /// The status and the reason are written together in ONE transaction
  /// on users/{uid}, so the account can never end up suspended without
  /// a reason (or the other way round). The transaction re-reads the
  /// account first, so it never acts on a stale screen: an Admin
  /// account, a missing users/{uid} entry or an account that is already
  /// suspended are refused with a clear message.
  ///
  /// Only the Admin flag is written here. The automatic suspension for
  /// missed deadlines is never stored (SuspensionService works it out
  /// from the applications), so it is not touched.
  ///
  /// The Firestore rules must allow this write for Admins only.
  Future<void> suspendUser({required String uid, required String reason}) {
    final cleanReason = reason.trim();
    return _guardWrite(() async {
      if (cleanReason.isEmpty) {
        throw const AdminDataException('يرجى كتابة سبب الإيقاف');
      }
      if (cleanReason.length > maxSuspensionReasonLength) {
        throw const AdminDataException(
          'سبب الإيقاف أطول من الحد المسموح ($maxSuspensionReasonLength حرف)',
        );
      }
      final adminUid = _currentAdminUid();
      if (adminUid == uid) {
        throw const AdminDataException('لا يمكن إيقاف حسابك الشخصي');
      }

      // The transaction returns why it refused (null = written), so
      // the message is never lost inside a platform exception.
      final refusal = await FirebaseFirestore.instance
          .runTransaction<String?>((transaction) async {
            final ref = _users.doc(uid);
            final snapshot = await transaction.get(ref);
            final data = snapshot.data();
            final targetError = _targetError(data);
            if (targetError != null) return targetError;
            if (AdminUserModel.readString(data!, 'accountStatus') ==
                AdminUserModel.statusSuspended) {
              return 'هذا الحساب موقوف بالفعل، تم تحديث البيانات';
            }
            transaction.update(ref, {
              'accountStatus': AdminUserModel.statusSuspended,
              'suspensionReason': cleanReason,
              'suspendedAt': FieldValue.serverTimestamp(),
              'suspendedBy': adminUid,
            });
            return null;
          })
          .timeout(_timeout);
      if (refusal != null) throw AdminDataException(refusal);
    });
  }

  /// Lifts an Admin suspension of [uid]: back to 'active', and the
  /// Admin's reason is cleared -- in ONE transaction.
  ///
  /// This only lifts what an Admin set. A Seeker who has reached
  /// WorkRules.failuresToSuspend missed deadlines stays suspended
  /// automatically until an Admin forgives a failure in
  /// SeekerFailuresCard (that count is never stored, so nothing here
  /// can erase it by accident).
  Future<void> unsuspendUser(String uid) {
    return _guardWrite(() async {
      final adminUid = _currentAdminUid();

      final refusal = await FirebaseFirestore.instance
          .runTransaction<String?>((transaction) async {
            final ref = _users.doc(uid);
            final snapshot = await transaction.get(ref);
            final data = snapshot.data();
            final targetError = _targetError(data);
            if (targetError != null) return targetError;
            if (AdminUserModel.readString(data!, 'accountStatus') !=
                AdminUserModel.statusSuspended) {
              return 'هذا الحساب غير موقوف حاليًا، تم تحديث البيانات';
            }
            transaction.update(ref, {
              'accountStatus': AdminUserModel.statusActive,
              'suspensionReason': FieldValue.delete(),
              'suspendedAt': FieldValue.delete(),
              'suspendedBy': FieldValue.delete(),
              'unsuspendedAt': FieldValue.serverTimestamp(),
              'unsuspendedBy': adminUid,
            });
            return null;
          })
          .timeout(_timeout);
      if (refusal != null) throw AdminDataException(refusal);
    });
  }

  /// The signed-in Admin's uid (the rules check that it really is one).
  String _currentAdminUid() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      throw const AdminDataException(
        'انتهت جلستك، الرجاء تسجيل الدخول مرة أخرى',
      );
    }
    return uid;
  }

  /// Why the Admin may not act on the account whose users/{uid} data is
  /// [data], or null when they may.
  String? _targetError(Map<String, dynamic>? data) {
    if (data == null) {
      return 'لا يوجد سجل حساب لهذا المستخدم، لذلك لا يمكن تغيير حالته';
    }
    if (AdminUserModel.readString(data, 'role') == AdminUserModel.roleAdmin) {
      return 'لا يمكن تغيير حالة حساب مشرف';
    }
    return null;
  }

  // ---------------------------------------------------------------
  // Dashboard
  // ---------------------------------------------------------------

  /// The Dashboard's numbers.
  ///
  /// The user statistics come from the SAME accounts the Admin Users
  /// page lists: getAllUsers() (users + seekers + providers merged,
  /// admins excluded) filtered by AdminUserModel.isVisibleOnUsersPage.
  /// So:
  ///   totalUsers  = every visible account (the Users page "الكل" tab)
  ///   seekers     = visible Seekers
  ///   providers   = approved Providers (the Users page Providers tab)
  ///   types       = approved Providers by identityType
  /// Pending, rejected and missing-status Providers are never counted
  /// as users or in a type.
  ///
  /// Pending requests stay a separate server count of providers whose
  /// verificationStatus is 'pending' (unchanged); when there are none
  /// this is simply 0.
  ///
  /// isFromCache follows the users read, so the Dashboard warns when it
  /// is showing numbers from the offline cache.
  Future<AdminReadResult<AdminDashboardStats>> getDashboardStats() {
    return _guard(() async {
      // Both reads run in parallel; if either fails, the whole load
      // fails with the usual Arabic message.
      final results = await Future.wait<Object>([
        getAllUsers(),
        _providers
            .where('verificationStatus', isEqualTo: 'pending')
            .count()
            .get()
            .timeout(_timeout),
      ]);
      final usersResult = results[0] as AdminReadResult<List<AdminUserModel>>;
      final pendingSnapshot = results[1] as AggregateQuerySnapshot;

      final visible = usersResult.data
          .where((user) => user.isVisibleOnUsersPage)
          .toList();
      final seekers = visible.where((user) => user.isSeeker).length;
      final providers = visible.where((user) => user.isProvider).toList();
      int providersOfType(String type) =>
          providers.where((user) => user.identityType == type).length;

      final stats = AdminDashboardStats(
        totalUsers: visible.length,
        seekers: seekers,
        providers: providers.length,
        pendingVerifications: pendingSnapshot.count ?? 0,
        companyProviders: providersOfType('company'),
        individualProviders: providersOfType('normalPerson'),
        expertProviders: providersOfType('expert'),
      );

      return AdminReadResult(stats, isFromCache: usersResult.isFromCache);
    });
  }

  // ---------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------

  /// Reads seekers/{uid} or providers/{uid} depending on [role].
  /// Returns null if the role is unknown.
  Future<DocumentSnapshot<Map<String, dynamic>>?> _readProfileDoc(
    String uid,
    String role,
  ) async {
    final CollectionReference<Map<String, dynamic>> collection;
    if (role == AdminUserModel.roleSeeker) {
      collection = _seekers;
    } else if (role == AdminUserModel.roleProvider) {
      collection = _providers;
    } else {
      return null;
    }

    return collection.doc(uid).get().timeout(_timeout);
  }

  /// Runs [action] and converts any failure into an AdminDataException
  /// with a clear Arabic message.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AdminDataException {
      rethrow;
    } on FirebaseException catch (e) {
      throw AdminDataException(messageForError(e.code));
    } on TimeoutException {
      throw const AdminDataException(
        'استغرق التحميل وقتًا طويلًا، تحققي من اتصالك بالإنترنت وحاولي مرة أخرى',
      );
    } catch (_) {
      throw const AdminDataException('حدث خطأ غير متوقع، حاولي مرة أخرى');
    }
  }

  /// Like [_guard], for actions that change data: a refused write gets
  /// a message about the action, not about reading.
  Future<T> _guardWrite<T>(Future<T> Function() action) async {
    try {
      return await _guard(action);
    } on AdminDataException catch (e) {
      if (e.message == messageForError('permission-denied')) {
        throw const AdminDataException('ليس لديك صلاحية لتنفيذ هذا الإجراء');
      }
      rethrow;
    }
  }

  /// Firestore error codes -> Arabic messages (mirrors
  /// AuthService.messageForError for Auth errors).
  static String messageForError(String code) {
    switch (code) {
      case 'permission-denied':
        return 'ليس لديك صلاحية لعرض هذه البيانات';
      case 'unauthenticated':
        return 'انتهت جلستك، الرجاء تسجيل الدخول مرة أخرى';
      case 'unavailable':
      case 'deadline-exceeded':
        return 'تعذر الاتصال بالخادم، تحققي من اتصالك بالإنترنت';
      case 'resource-exhausted':
        return 'تم تجاوز حد الاستخدام المجاني مؤقتًا، حاولي لاحقًا';
      case 'not-found':
        return 'لم يتم العثور على البيانات المطلوبة';
      default:
        return 'حدث خطأ غير متوقع، حاولي مرة أخرى';
    }
  }
}

/// A profile document together with the role implied by the collection
/// it was read from.
class _Profile {
  const _Profile(this.data, this.role);

  final Map<String, dynamic> data;
  final String role;
}

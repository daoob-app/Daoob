import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// One phone number = one account. Mirrors `emailIndex`: the Firestore
/// collection `phoneIndex/{phone}` holds `{uid}` of the account that
/// owns the number, so registration and account editing can refuse a
/// number another account already uses.
///
/// The document id is the stored phone format, "05XXXXXXXX".
///
/// Security rules make sure an account can only claim a number that is
/// its own `users.phone`, and can only remove its own entry.
class PhoneIndexService {
  static const String collection = 'phoneIndex';

  /// Shown under the phone field when the number is already used.
  static const String takenMessage = 'رقم الجوال مسجل مسبقًا';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// "5XXXXXXXX" (the 9 digits the phone field holds) or "05XXXXXXXX"
  /// (the stored format) -> "05XXXXXXXX".
  static String key(String phone) {
    final digits = phone.trim();
    return digits.startsWith('0') ? digits : '0$digits';
  }

  DocumentReference<Map<String, dynamic>> ref(String phone) =>
      _firestore.collection(collection).doc(key(phone));

  /// True if another account (not [exceptUid]) already uses [phone].
  ///
  /// Like isEmailRegistered: if the check itself fails (no connection),
  /// it returns false so a flaky network doesn't block the user -- the
  /// security rules still refuse the write if the number is taken.
  Future<bool> isTaken(String phone, {String? exceptUid}) async {
    try {
      final doc = await ref(phone).get();
      if (!doc.exists) return false;
      final owner = doc.data()?['uid'];
      return owner != exceptUid;
    } catch (_) {
      return false;
    }
  }

  /// Adds the phoneIndex changes for an account edit to [batch], so
  /// they are saved together with the new `users.phone` (all or none):
  ///  - number changed: claim the new one, release the old one (only if
  ///    this account owns it -- an old duplicate may belong to another).
  ///  - number unchanged: list it if it isn't listed yet.
  Future<void> addEditToBatch(
    WriteBatch batch, {
    required String uid,
    required String oldPhone,
    required String newPhone,
  }) async {
    final oldKey = oldPhone.trim().isEmpty ? '' : key(oldPhone);
    final newKey = key(newPhone);

    final newDoc = await ref(newKey).get();
    if (!newDoc.exists) batch.set(ref(newKey), {'uid': uid});

    if (oldKey.isNotEmpty && oldKey != newKey) {
      final oldDoc = await ref(oldKey).get();
      if (oldDoc.exists && oldDoc.data()?['uid'] == uid) {
        batch.delete(ref(oldKey));
      }
    }
  }

  /// Fills the index for accounts created before it existed. Called on
  /// login: reads the account's stored phone and lists it if it isn't
  /// listed yet (if another account already listed the same number --
  /// an old duplicate -- it is left alone). Never throws: login must
  /// not fail because of it.
  Future<void> ensureForCurrentUser() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final user = await _firestore.collection('users').doc(uid).get();
      final phone = (user.data()?['phone'] as String?)?.trim() ?? '';
      if (phone.isEmpty) return;
      final doc = await ref(phone).get();
      if (doc.exists) return;
      await ref(phone).set({'uid': uid});
    } catch (_) {
      // Best effort only.
    }
  }
}

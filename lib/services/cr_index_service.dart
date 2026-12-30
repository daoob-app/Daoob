import 'package:cloud_firestore/cloud_firestore.dart';

/// Unique commercial-registration number ownership for company providers.
/// Enforce matching ownership in Firestore Security Rules / trusted backend.
class CrIndexService {
  static const collection = 'crIndex';
  static const takenMessage = 'رقم السجل التجاري مسجل مسبقًا لشركة أخرى';

  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  static String key(String number) => number.trim();

  DocumentReference<Map<String, dynamic>> ref(String number) =>
      firestore.collection(collection).doc(key(number));

  Future<bool> isTaken(String number, {String? exceptUid}) async {
    final doc = await ref(number).get(const GetOptions(source: Source.server));
    return doc.exists && doc.data()?['uid'] != exceptUid;
  }

  /// All transaction reads must come before transaction writes.
  Future<void> changeInTransaction(
    Transaction tx, {
    required String uid,
    required String? oldNumber,
    required String? newNumber,
  }) async {
    final oldKey = key(oldNumber ?? '');
    final newKey = key(newNumber ?? '');
    if (newKey.isEmpty) return;

    final newRef = ref(newKey);
    final newDoc = await tx.get(newRef);
    if (newDoc.exists && newDoc.data()?['uid'] != uid) {
      throw CrNumberTakenException();
    }

    DocumentReference<Map<String, dynamic>>? oldRef;
    bool deleteOld = false;
    if (oldKey.isNotEmpty && oldKey != newKey) {
      oldRef = ref(oldKey);
      final oldDoc = await tx.get(oldRef);
      deleteOld = oldDoc.exists && oldDoc.data()?['uid'] == uid;
    }

    if (!newDoc.exists) tx.set(newRef, {'uid': uid});
    if (deleteOld) tx.delete(oldRef!);
  }
}

class CrNumberTakenException implements Exception {
  @override
  String toString() => CrIndexService.takenMessage;
}

import 'package:cloud_firestore/cloud_firestore.dart';

import '../features/seeker/models/seeker_model.dart';
import 'phone_index_service.dart';

class SeekerService {
  final CollectionReference _seekers = FirebaseFirestore.instance.collection(
    'seekers',
  );
  final CollectionReference _users = FirebaseFirestore.instance.collection(
    'users',
  );

  // Save a new seeker's data
  Future<void> saveSeeker(SeekerModel seeker) async {
    await _seekers.doc(seeker.uid).set(seeker.toMap());

    // Keep a small entry in "users" for role-based routing after login
    await _users.doc(seeker.uid).set({
      'email': seeker.email,
      'phone': seeker.phone,
      'role': 'seeker',
    });
    await FirebaseFirestore.instance
        .collection('emailIndex')
        .doc(seeker.email.trim().toLowerCase())
        .set({'uid': seeker.uid});
    // After "users": the rules check the number is this account's phone.
    await PhoneIndexService().ref(seeker.phone).set({'uid': seeker.uid});
  }

  // Get a seeker's data by uid
  Future<SeekerModel?> getSeeker(String uid) async {
    final doc = await _seekers.doc(uid).get();
    if (doc.exists) {
      return SeekerModel.fromMap(doc.data() as Map<String, dynamic>, uid);
    }
    return null;
  }

  // Update an existing seeker's data
  Future<void> updateSeeker(SeekerModel seeker) async {
    final userRef = _users.doc(seeker.uid);
    final userDoc = await userRef.get();
    final oldPhone =
        (userDoc.data() as Map<String, dynamic>?)?['phone'] as String? ?? '';

    // One batch: the profile, "users" (role-routing + phone) and the
    // phone index are saved together or not at all.
    final batch = FirebaseFirestore.instance.batch();
    batch.update(_seekers.doc(seeker.uid), seeker.toMap());
    batch.update(userRef, {
      'email': seeker.email,
      'phone': seeker.phone,
    });
    await PhoneIndexService().addEditToBatch(
      batch,
      uid: seeker.uid,
      oldPhone: oldPhone,
      newPhone: seeker.phone,
    );
    await batch.commit();
  }
}

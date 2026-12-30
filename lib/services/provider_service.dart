import 'package:cloud_firestore/cloud_firestore.dart';

import '../features/provider/models/provider_model.dart';
import 'phone_index_service.dart';
import 'cr_index_service.dart';

class ProviderService {
  final CollectionReference _providers = FirebaseFirestore.instance.collection(
    'providers',
  );
  final CollectionReference _users = FirebaseFirestore.instance.collection(
    'users',
  );

  // Save a new provider's data
  Future<void> saveProvider(ProviderModel provider) async {
    final firestore = FirebaseFirestore.instance;
    final isCompany = provider.identityType == 'company';
    await firestore.runTransaction((tx) async {
      if (isCompany) {
        await CrIndexService().changeInTransaction(
          tx,
          uid: provider.uid,
          oldNumber: null,
          newNumber: provider.commercialRegistrationNumber,
        );
      }
      tx.set(_providers.doc(provider.uid), provider.toMap());
      tx.set(_users.doc(provider.uid), {
        'email': provider.email,
        'phone': provider.phone,
        'role': 'provider',
      });
      tx.set(firestore.collection('emailIndex')
          .doc(provider.email.trim().toLowerCase()), {'uid': provider.uid});
      tx.set(PhoneIndexService().ref(provider.phone), {'uid': provider.uid});
    });
    await createProviderPublicProfile(provider);
  }

  // Get a provider's data by uid
  Future<ProviderModel?> getProvider(String uid) async {
    final doc = await _providers.doc(uid).get();
    if (doc.exists) {
      return ProviderModel.fromMap(doc.data() as Map<String, dynamic>, uid);
    }
    return null;
  }

  
 // Update an existing provider's data

Future<void> updateProvider(ProviderModel provider) async {
  final name = provider.identityType == 'company' &&
          provider.companyName.trim().isNotEmpty
      ? provider.companyName.trim()
      : '${provider.firstName} ${provider.lastName}'.trim();

  final publicProfileRef = FirebaseFirestore.instance
      .collection('provider_public_profiles')
      .doc(provider.uid);

  final publicProfileDoc = await publicProfileRef.get();

  final userRef = _users.doc(provider.uid);
  final userDoc = await userRef.get();
  final oldPhone =
      (userDoc.data() as Map<String, dynamic>?)?['phone'] as String? ?? '';

  final oldProviderDoc = await _providers.doc(provider.uid).get();
  final oldProviderData = oldProviderDoc.data() as Map<String, dynamic>?;
  final oldCr = (oldProviderData?['commercialRegistrationNumber'] as String?) ?? '';
  final phoneIndex = PhoneIndexService();
  final newPhoneRef = phoneIndex.ref(provider.phone);
  final oldPhoneRef = oldPhone.isEmpty ? null : phoneIndex.ref(oldPhone);

  await FirebaseFirestore.instance.runTransaction((tx) async {
    final newPhoneDoc = await tx.get(newPhoneRef);
    if (newPhoneDoc.exists && newPhoneDoc.data()?['uid'] != provider.uid) {
      throw StateError('رقم الجوال مسجل مسبقًا');
    }
    final oldPhoneDoc = oldPhoneRef != null && oldPhoneRef.path != newPhoneRef.path
        ? await tx.get(oldPhoneRef)
        : null;

    // Check index ownership before making any writes.
    if (provider.identityType == 'company') {
      await CrIndexService().changeInTransaction(
        tx,
        uid: provider.uid,
        oldNumber: oldCr,
        newNumber: provider.commercialRegistrationNumber,
      );
    }

    tx.update(userRef, {'email': provider.email, 'phone': provider.phone});
    tx.update(_providers.doc(provider.uid), provider.toMap());
    if (!newPhoneDoc.exists) tx.set(newPhoneRef, {'uid': provider.uid});
    if (oldPhoneDoc != null && oldPhoneDoc.exists &&
        oldPhoneDoc.data()?['uid'] == provider.uid) {
      tx.delete(oldPhoneRef!);
    }
    if (publicProfileDoc.exists) {
      tx.update(publicProfileRef, {
        'name': name,
        'identityType': provider.identityType,
        'companyName': provider.companyName,
        'avatarAsset': provider.avatarAsset,
      });
    } else {
      tx.set(publicProfileRef, {
        'name': name,
        'identityType': provider.identityType,
        'companyName': provider.companyName,
        'avatarAsset': provider.avatarAsset,
        'rating': 0.0,
      });
    }
  });
}



Future<void> createProviderPublicProfile(
  ProviderModel provider,
) async {
  final name = provider.identityType == 'company' &&
          provider.companyName.trim().isNotEmpty
      ? provider.companyName.trim()
      : '${provider.firstName} ${provider.lastName}'.trim();

  await FirebaseFirestore.instance
      .collection('provider_public_profiles')
      .doc(provider.uid)
      .set({
       'name': name,
       'rating': provider.rating,
       'identityType': provider.identityType,
       'companyName': provider.companyName,
       'avatarAsset': provider.avatarAsset,
       });
      }

Future<void> updateProviderPublicProfileName(
  ProviderModel provider,
) async {
  final name = provider.identityType == 'company' &&
          provider.companyName.trim().isNotEmpty
      ? provider.companyName.trim()
      : '${provider.firstName} ${provider.lastName}'.trim();

  await FirebaseFirestore.instance
      .collection('provider_public_profiles')
      .doc(provider.uid)
      .update({
        'name': name,
      });
}


/// Copies the Provider's profile picture to their public profile, so
/// Seekers see it (e.g. on the chats list). For accounts that chose a
/// picture before the public profile carried it. Best effort, only
/// writes when it differs.
Future<void> syncPublicAvatar(ProviderModel provider) async {
  try {
    final ref = FirebaseFirestore.instance
        .collection('provider_public_profiles')
        .doc(provider.uid);
    final doc = await ref.get();
    if (!doc.exists) return;
    if ((doc.data()?['avatarAsset'] ?? '') == provider.avatarAsset) return;
    await ref.update({'avatarAsset': provider.avatarAsset});
  } catch (_) {}
}
}

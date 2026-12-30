import 'package:cloud_firestore/cloud_firestore.dart';

/// The name shown in gray under «قيّم الباحث» / «قيّم مقدم الفرصة».
/// A Provider shows its company name when it is a company.
class RatingNames {
  RatingNames._();

  static final Map<String, String> _cache = {};

  static Future<String?> of(String uid, {required bool isProvider}) async {
    if (uid.isEmpty) return null;
    final key = '${isProvider ? 'p' : 's'}$uid';
    final cached = _cache[key];
    if (cached != null) return cached;

    try {
      final db = FirebaseFirestore.instance;
      var name = '';
      if (isProvider) {
        final data = (await db
                .collection('provider_public_profiles')
                .doc(uid)
                .get())
            .data();
        final company = (data?['companyName'] ?? '').toString().trim();
        final plain = (data?['name'] ?? '').toString().trim();
        name = data?['identityType'] == 'company' && company.isNotEmpty
            ? company
            : plain;
      } else {
        final data = (await db.collection('seekers').doc(uid).get()).data();
        name = '${data?['firstName'] ?? ''} ${data?['lastName'] ?? ''}'.trim();
      }
      if (name.isEmpty) return null;
      _cache[key] = name;
      return name;
    } catch (_) {
      return null;
    }
  }
}
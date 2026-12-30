import 'package:cloud_firestore/cloud_firestore.dart';

class ExpertiseField {
  final String id;
  final String nameAr;
  final int order;

  const ExpertiseField({
    required this.id,
    required this.nameAr,
    required this.order,
  });

  factory ExpertiseField.fromFirestore(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    return ExpertiseField(
      id: doc.id,
      nameAr: data['nameAr'] as String? ?? '',
      order: (data['order'] as num?)?.toInt() ?? 0,
    );
  }
}

class ExpertiseFieldService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<ExpertiseField>> getActiveFields() async {
    final snapshot = await _firestore
        .collection('expertise_fields')
        .where('isActive', isEqualTo: true)
        .get();

    final fields = snapshot.docs
        .map(ExpertiseField.fromFirestore)
        .where((field) => field.nameAr.trim().isNotEmpty)
        .toList();

    fields.sort((a, b) => a.order.compareTo(b.order));

    return fields;
  }
    /// Maps stored field ids back to their Arabic names, for screens that
  /// display a Provider's expertise. Ids are what we store; names are
  /// only for display, so renaming a field in Firestore updates every
  /// account at once.
  ///
  /// An id with no matching document (a deleted field) falls back to
  /// the id itself, so the screen still renders instead of breaking.
  Future<List<String>> namesForIds(List<String> ids) async {
    if (ids.isEmpty) return [];

    final all = await getActiveFields();

    return ids.map((id) {
      final match = all.where((field) => field.id == id);
      return match.isEmpty ? id : match.first.nameAr;
    }).toList();
  }
}

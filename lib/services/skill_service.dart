
import 'package:cloud_firestore/cloud_firestore.dart';

class SeekerSkill {
  final String id;
  final String nameAr;
  final int order;

  const SeekerSkill({
    required this.id,
    required this.nameAr,
    required this.order,
  });

  factory SeekerSkill.fromFirestore(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    return SeekerSkill(
      id: doc.id,
      nameAr: data['nameAr'] as String? ?? '',
      order: (data['order'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Every skill in Firestore, looked up by id, for turning the ids we
/// store back into Arabic names (same idea as
/// ExpertiseFieldService.namesForIds).
///
/// Older documents stored the Arabic name instead of the id. Both
/// methods accept either, so that data keeps working without a
/// migration: [nameOf] leaves a stored name as it is, and [idOf] maps
/// a stored name to its id.
class SkillCatalog {
  SkillCatalog(List<SeekerSkill> skills)
    : _byId = {for (final skill in skills) skill.id: skill},
      _idByName = {for (final skill in skills) skill.nameAr.trim(): skill.id};

  static final SkillCatalog empty = SkillCatalog(const []);

  final Map<String, SeekerSkill> _byId;
  final Map<String, String> _idByName;

  /// The Arabic name for a stored value. An unknown id (a deleted skill)
  /// falls back to the value itself, so the screen still renders.
  String nameOf(String value) => _byId[value]?.nameAr ?? value.trim();

  /// The id for a stored value: an id stays as it is, an old Arabic name
  /// becomes its id.
  String idOf(String value) =>
      _byId.containsKey(value) ? value : (_idByName[value.trim()] ?? value.trim());

  List<String> namesFor(Iterable<String> values) =>
      values.map(nameOf).toList();

  /// Ids in the same order, without duplicates (an old name and its id
  /// on the same document count once).
  List<String> idsFor(Iterable<String> values) {
    final seen = <String>{};
    return values.map(idOf).where(seen.add).toList();
  }
}

class SkillService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Read once per app run: the list is small and changes rarely, and
  /// several screens need it. A failed read is not cached, so the next
  /// screen tries again.
  static Future<SkillCatalog>? _catalogFuture;
  static SkillCatalog? _cachedCatalog;

  /// The catalog if it has been read already, for screens that want to
  /// draw names on the first frame.
  static SkillCatalog? get cachedCatalog => _cachedCatalog;

  /// All skills, active or not, so an opportunity that still lists a
  /// skill that was later deactivated still shows its name.
  Future<SkillCatalog> getCatalog() {
    return _catalogFuture ??= _loadCatalog();
  }

  Future<SkillCatalog> _loadCatalog() async {
    try {
      final snapshot = await _firestore.collection('skills').get();
      final catalog = SkillCatalog(
        snapshot.docs
            .map(SeekerSkill.fromFirestore)
            .where((skill) => skill.nameAr.trim().isNotEmpty)
            .toList(),
      );
      _cachedCatalog = catalog;
      return catalog;
    } catch (_) {
      _catalogFuture = null;
      rethrow;
    }
  }

  /// Stored ids -> Arabic names, for screens that display skills.
  /// If the catalog can't be read, the stored values are returned as
  /// they are rather than failing the whole screen.
  Future<List<String>> namesForIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    try {
      return (await getCatalog()).namesFor(ids);
    } catch (_) {
      return List<String>.from(ids);
    }
  }

  Future<List<SeekerSkill>> getActiveSkills() async {
    final snapshot = await _firestore
        .collection('skills')
        .where('isActive', isEqualTo: true)
        .get();

    final skills = snapshot.docs
        .map(SeekerSkill.fromFirestore)
        .where((skill) => skill.nameAr.trim().isNotEmpty)
        .toList();

    skills.sort((a, b) => a.order.compareTo(b.order));

    return skills;
  }
}

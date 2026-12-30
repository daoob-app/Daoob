import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

/// One work in a Seeker's portfolio, `portfolio/{applicationId}`.
///
/// It holds only what others may see: the watermarked low-quality
/// previews of the final approved version, the title, the skills, the
/// date, and the stars the Provider gave for THIS job. Never the
/// Provider's name, the amount, the links or the chat.
///
/// [visible]: the Seeker's eye icon (starts false: hidden).
/// [revoked]: the Provider withdrew the permission: locked for good,
/// hidden, and the eye does nothing.
class PortfolioItem {
  const PortfolioItem({
    required this.applicationId,
    required this.seekerId,
    required this.opportunityId,
    required this.title,
    required this.skillIds,
    required this.previews,
    required this.providerType,
    required this.visible,
    required this.revoked,
    this.stars,
    this.note,
    this.completedAt,
  });

  static const String collection = 'portfolio';

  final String applicationId;
  final String seekerId;
  final String opportunityId;
  final String title;

  /// Skill ids (resolve names with the skills catalog, as elsewhere).
  final List<String> skillIds;
  final List<Uint8List> previews;

  /// 'company' | 'expert' | 'normalPerson': shown instead of a name.
  final String providerType;
  final bool visible;
  final bool revoked;

  /// 1-5, or null if the Provider has not rated this job.
  final int? stars;
  final String? note;
  final DateTime? completedAt;

  /// Shown to others only when visible and not withdrawn.
  bool get isPublic => visible && !revoked;

  /// «شركة» / «خبير» / «فرد».
  String get providerTypeLabel => switch (providerType) {
    'company' => 'شركة',
    'expert' => 'خبير',
    _ => 'فرد',
  };

  factory PortfolioItem.fromMap(Map<String, dynamic> map, String id) {
    final previews = <Uint8List>[];
    final raw = map['previews'];
    if (raw is List) {
      for (final item in raw) {
        if (item is! String) continue;
        try {
          previews.add(base64Decode(item));
        } catch (_) {
          // One unreadable preview must not hide the others.
        }
      }
    }
    final done = map['completedAt'];
    return PortfolioItem(
      applicationId: id,
      seekerId: map['seekerId'] as String? ?? '',
      opportunityId: map['opportunityId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      skillIds: List<String>.from(map['skills'] ?? const []),
      previews: previews,
      providerType: map['providerType'] as String? ?? 'normalPerson',
      visible: map['visible'] == true,
      revoked: map['revoked'] == true,
      stars: map['stars'] is num ? (map['stars'] as num).toInt() : null,
      note: map['note'] is String ? map['note'] as String : null,
      completedAt: done is Timestamp ? done.toDate() : null,
    );
  }
}
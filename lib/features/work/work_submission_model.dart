import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

/// One delivered version, `applications/{id}/submissions/{version}`.
/// Open to both sides: it holds only the watermarked previews and what
/// was delivered (counts), never the links or the original images.
class WorkSubmission {
  const WorkSubmission({
    required this.version,
    required this.note,
    required this.previews,
    required this.linkCount,
    required this.imageCount,
    required this.isFinal,
    this.submittedAt,
  });

  static const String collection = 'submissions';

  final int version;
  final String note;

  /// Watermarked, low-quality JPEG previews (Base64 in Firestore).
  final List<Uint8List> previews;
  final int linkCount;
  final int imageCount;

  /// Delivered after the last revision: approved by itself.
  final bool isFinal;
  final DateTime? submittedAt;

  int get itemCount => linkCount + imageCount;

  factory WorkSubmission.fromMap(Map<String, dynamic> map, String id) {
    final raw = map['previews'];
    final previews = <Uint8List>[];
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
    final version = map['version'];
    return WorkSubmission(
      version: version is num ? version.toInt() : int.tryParse(id) ?? 1,
      note: map['note'] is String ? map['note'] as String : '',
      previews: previews,
      linkCount: map['linkCount'] is num ? (map['linkCount'] as num).toInt() : 0,
      imageCount:
          map['imageCount'] is num ? (map['imageCount'] as num).toInt() : 0,
      isFinal: map['isFinal'] == true,
      submittedAt: map['submittedAt'] is Timestamp
          ? (map['submittedAt'] as Timestamp).toDate()
          : null,
    );
  }
}

/// The files of one version that the Provider gets only after approval:
/// `applications/{id}/originals/v{version}` (links) and
/// `applications/{id}/originals/v{version}_{index}` (one original image
/// each, so no document passes Firestore's 1 MB limit).
class WorkOriginals {
  const WorkOriginals({
    required this.version,
    required this.links,
    required this.images,
  });

  static const String collection = 'originals';

  static String linksDocId(int version) => 'v$version';
  static String imageDocId(int version, int index) => 'v${version}_$index';

  final int version;
  final List<String> links;
  final List<Uint8List> images;

  bool get isEmpty => links.isEmpty && images.isEmpty;
}

/// What the Seeker picked on the delivery screen, ready to upload.
class WorkDelivery {
  const WorkDelivery({
    required this.links,
    required this.originals,
    required this.previews,
    required this.note,
  });

  final List<String> links;

  /// The original images as picked (JPG/PNG bytes).
  final List<Uint8List> originals;

  /// Their watermarked previews, same order.
  final List<Uint8List> previews;
  final String note;

  bool get isEmpty => links.isEmpty && originals.isEmpty;
}

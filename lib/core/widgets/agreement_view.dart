import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_decorations.dart';
import '../theme/app_text_styles.dart';
import 'bar_section_card.dart';
import 'honeycomb_page_scaffold.dart';

/// Shows an agreement stored in Firestore: `agreements/{docId}` with
/// `title` (string) and `sections` (array of {title, body}).
/// Readable without signing in, so it also works during registration.
class AgreementView extends StatefulWidget {
  const AgreementView({
    super.key,
    required this.docId,
    required this.fallbackTitle,
    this.notice,
  });

  final String docId;
  final String fallbackTitle;

  /// Optional honey note above the clauses.
  final String? notice;

  @override
  State<AgreementView> createState() => _AgreementViewState();
}

class _AgreementViewState extends State<AgreementView> {
  late Future<DocumentSnapshot<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _load() {
    return FirebaseFirestore.instance
        .collection('agreements')
        .doc(widget.docId)
        .get();
  }

  void _retry() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final title = (data?['title'] as String?) ?? widget.fallbackTitle;

        return HoneycombPageScaffold(
          title: title,
          headerHeight: 170,
          sheetTopGap: 44,
          titleSize: 24,
          scrollable: false,
          sheetPadding: EdgeInsets.zero,
          child: _content(snapshot, data),
        );
      },
    );
  }

  Widget _content(
    AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>> snapshot,
    Map<String, dynamic>? data,
  ) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const Center(child: CircularProgressIndicator());
    }

    final raw = data?['sections'] ?? data?['section'];
    if (snapshot.hasError || raw is! List || raw.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'تعذر تحميل الاتفاقية. تحقق من الاتصال بالإنترنت وحاول مرة أخرى.',
                textAlign: TextAlign.center,
                style: AppTextStyles.body,
              ),
              const SizedBox(height: 12),
              TextButton(onPressed: _retry, child: const Text('إعادة المحاولة')),
            ],
          ),
        ),
      );
    }

    final sections = [
      for (final item in raw)
        if (item is Map)
          (
            title: (item['title'] ?? '').toString(),
            body: (item['body'] ?? '').toString(),
          ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        if (widget.notice != null) ...[
          _noticeCard(widget.notice!),
          const SizedBox(height: 14),
        ],
        for (var i = 0; i < sections.length; i++) ...[
          _section(i + 1, sections[i].title, sections[i].body),
          if (i != sections.length - 1) const SizedBox(height: 14),
        ],
      ],
    );
  }

  /// Honey box at the top (e.g. "read it, then come back and agree").
  Widget _noticeCard(String text) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppDecorations.honeyCream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppDecorations.honeyBorder),
      ),
      child: Row(
        children: [
          TintedIconTile(
            icon: Icons.verified_user_outlined,
            color: AppColors.honeyDark,
            background: AppColors.honey.withValues(alpha: 0.35),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodySmall.copyWith(height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  /// One clause: a honey number circle, its title and its text.
  Widget _section(int number, String title, String body) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: BarSectionCard.shadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: AppColors.honey,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '$number',
              style: AppTextStyles.titleBold.copyWith(fontSize: 16),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _cleanTitle(title),
                  style: AppTextStyles.titleBold.copyWith(fontSize: 17),
                ),
                const SizedBox(height: 6),
                Text(
                  _westernDigits(body),
                  style: AppTextStyles.bodySmall.copyWith(
                    fontSize: 15,
                    height: 1.7,
                    color: AppColors.textBrown.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The stored titles start with their number («١. الدفع»); the number
  /// is now drawn in the circle, so it is taken off the text.
  static String _cleanTitle(String title) {
    return title.replaceFirst(RegExp(r'^\s*[0-9٠-٩]+\s*[\.\-\)–:]\s*'), '');
  }

  /// ٠-٩ → 0-9, like the amounts and dates everywhere else in the app.
  static String _westernDigits(String text) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      text = text.replaceAll(arabic[i], '$i');
    }
    return text;
  }
}
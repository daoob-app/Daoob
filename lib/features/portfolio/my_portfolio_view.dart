import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_message_dialog.dart';
import '../../core/widgets/honeycomb_app_bar.dart';
import '../../core/widgets/state_message_view.dart';
import '../../services/portfolio_service.dart';
import 'portfolio_item_model.dart';
import 'portfolio_work_view.dart';
import 'portfolio_preview.dart';

/// An approved work that can still be added (the Provider allowed it,
/// it has an image, and the Seeker has not added it yet).
class _Addable {
  const _Addable(this.applicationId, this.title);
  final String applicationId;
  final String title;
}

/// «معرض أعمالي»: a grid of the Seeker's works, hidden ones included.
/// The eye icon on a work shows / hides it for everyone else. The «+»
/// in the header appears only when there is an eligible work to add.
class MyPortfolioView extends StatefulWidget {
  const MyPortfolioView({super.key});

  @override
  State<MyPortfolioView> createState() => _MyPortfolioViewState();
}

class _MyPortfolioViewState extends State<MyPortfolioView> {
  final PortfolioService _service = PortfolioService();
  late final Stream<List<PortfolioItem>> _items = _service.watchMine();
  late final Future<List<_Addable>> _addable = _loadAddable();
  final Set<String> _busy = {};
  
  @override
  void initState() {
    super.initState();
    _service.syncReviews();
  }

  Future<List<_Addable>> _loadAddable() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const [];
    final db = FirebaseFirestore.instance;
    final result = <_Addable>[];
    try {
      final snap = await db
          .collection('applications')
          .where('seekerId', isEqualTo: uid)
          .where('workApproved', isEqualTo: true)
          .get();
      for (final doc in snap.docs) {
        if (doc.data()['portfolioRevoked'] == true) continue;
        if (!await _service.canOffer(doc.id)) continue;
        final oppId = doc.data()['opportunityId'] as String?;
        var title = 'عمل منجز';
        if (oppId != null) {
          final opp = (await db.collection('opportunities').doc(oppId).get())
              .data();
          title = (opp?['title'] as String?) ?? title;
        }
        result.add(_Addable(doc.id, title));
      }
    } on FirebaseException {
      // Nothing to offer if it cannot be read.
    }
    return result;
  }

  Future<void> _toggle(PortfolioItem item) async {
    if (_busy.contains(item.applicationId)) return;
    setState(() => _busy.add(item.applicationId));
    try {
      await _service.setVisible(item.applicationId, !item.visible);
    } on PortfolioException catch (e) {
      if (mounted) {
        await AppMessageDialog.error(
          context,
          title: 'تعذر التنفيذ',
          message: e.message,
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(item.applicationId));
    }
  }

  /// Returns true when the work was added.
  Future<bool> _add(_Addable work) async {
    try {
      await _service.addApprovedWork(work.applicationId);
      return true;
    } on PortfolioException catch (e) {
      if (mounted) {
        await AppMessageDialog.error(
          context,
          title: 'تعذرت الإضافة',
          message: e.message,
        );
      }
      return false;
    }
  }

  void _openAddSheet(List<_Addable> works) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AddSheet(works: works, onAdd: _add),
    );
  }

  Widget _plusButton(List<_Addable> works) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.white,
          shape: BoxShape.circle,
        ),
        child: IconButton(
          tooltip: 'إضافة عمل',
          icon: const Icon(Icons.add_rounded, color: AppColors.textBrown),
          onPressed: () => _openAddSheet(works),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PortfolioItem>>(
      stream: _items,
      builder: (context, snapshot) {
        final loading =
            snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData;
        final items = snapshot.data ?? const <PortfolioItem>[];
        final have = items.map((e) => e.applicationId).toSet();

        return FutureBuilder<List<_Addable>>(
          future: _addable,
          builder: (context, addableSnap) {
            final addable = [
              for (final w in addableSnap.data ?? const <_Addable>[])
                if (!have.contains(w.applicationId)) w,
            ];

            return Scaffold(
              backgroundColor: const Color(0xFFF5F9FF),
              appBar: const HoneycombAppBar(title: 'معرض أعمالي'),
              floatingActionButton: addable.isEmpty
                  ? null
                  : FloatingActionButton.extended(
                      onPressed: () => _openAddSheet(addable),
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: AppColors.white,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('إضافة عمل'),
                    ),
              body: loading
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty
                  ? const StateMessageView(
                      imageAsset: 'assets/images/character/bee_back_view.png',
                      title: 'لا توجد أعمال بعد',
                      message:
                          'ستظهر هنا الأعمال التي يسمح مقدم الفرصة بعرضها بعد اعتمادها.',
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.72,
                          ),
                      itemCount: items.length,
                      itemBuilder: (_, i) => _card(items[i]),
                    ),
            );
          },
        );
      },
    );
  }

  Widget _card(PortfolioItem item) {
    final busy = _busy.contains(item.applicationId);
    final hidden = !item.isPublic;

    return Material(
      color: AppColors.white,
      elevation: 2,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PortfolioWorkView(item: item)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Opacity(
                    opacity: hidden ? 0.55 : 1,
                    child: item.previews.isEmpty
                        ? Container(color: AppColors.backgroundBlue)
                        : PortfolioImage(bytes: item.previews.first),
                  ),
                  PositionedDirectional(
                    top: 8,
                    end: 8,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.white,
                        shape: BoxShape.circle,
                      ),
                      child: item.revoked
                          ? const Icon(
                              Icons.lock_outline,
                              size: 18,
                              color: AppColors.grey,
                            )
                          : busy
                          ? const Padding(
                              padding: EdgeInsets.all(9),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : IconButton(
                              padding: EdgeInsets.zero,
                              tooltip: item.visible
                                  ? 'إخفاء العمل'
                                  : 'إظهار العمل',
                              onPressed: () => _toggle(item),
                              icon: Icon(
                                item.visible
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_outlined,
                                size: 20,
                                color: item.visible
                                    ? AppColors.primaryBlue
                                    : AppColors.grey,
                              ),
                            ),
                    ),
                  ),
                  if (!item.revoked)
                    PositionedDirectional(
                      start: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: hidden
                              ? AppColors.textBrown.withValues(alpha: 0.75)
                              : AppColors.successDark.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          hidden ? 'مخفي عن الآخرين' : 'ظاهر للآخرين',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: AppTextStyles.labelBold.copyWith(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (item.stars != null)
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: AppColors.honey,
                        ),
                        const SizedBox(width: 3),
                        Text('${item.stars}', style: AppTextStyles.captionBold),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The list behind the header «+»: works that can still be added.
class _AddSheet extends StatefulWidget {
  const _AddSheet({required this.works, required this.onAdd});

  final List<_Addable> works;
  final Future<bool> Function(_Addable work) onAdd;

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  late final List<_Addable> _left = [...widget.works];
  String? _busyId;

  Future<void> _add(_Addable work) async {
    if (_busyId != null) return;
    setState(() => _busyId = work.applicationId);
    final ok = await widget.onAdd(work);
    if (!mounted) return;
    setState(() {
      _busyId = null;
      if (ok) _left.remove(work);
    });
    if (ok && _left.isEmpty) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 45,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text('إضافة عمل إلى معرضي', style: AppTextStyles.titleBold),
              const SizedBox(height: 12),
              for (final w in _left)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          w.title,
                          style: AppTextStyles.labelBold,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _busyId == null ? () => _add(w) : null,
                        child: _busyId == w.applicationId
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('إضافة'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
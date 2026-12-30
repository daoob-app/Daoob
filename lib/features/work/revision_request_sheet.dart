import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/work_service.dart';
import '../seeker/models/seeker_application_model.dart';
import 'work_rules.dart';

/// Provider -- «طلب تعديل».
///
/// A normal revision is free text. The LAST allowed revision is a
/// numbered list (at least one point), with a warning that the next
/// version is approved by itself: it stops open-ended requests and keeps
/// a record of exactly what was asked if it isn't fixed.
///
/// The request is posted in the chat (which opens again for it). If less
/// than [WorkRules.extensionThreshold] is left before the deadline, the
/// sheet says the deadline will be extended by
/// [WorkRules.extensionLength].
///
/// Returns the [RevisionResult] once sent, or null.
class RevisionRequestSheet extends StatefulWidget {
  const RevisionRequestSheet({
    super.key,
    required this.application,
    required this.dueAt,
  });

  final SeekerApplicationModel application;
  final DateTime? dueAt;

  static Future<RevisionResult?> show(
    BuildContext context, {
    required SeekerApplicationModel application,
    required DateTime? dueAt,
  }) {
    return showModalBottomSheet<RevisionResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) =>
          RevisionRequestSheet(application: application, dueAt: dueAt),
    );
  }

  @override
  State<RevisionRequestSheet> createState() => _RevisionRequestSheetState();
}

class _RevisionRequestSheetState extends State<RevisionRequestSheet> {
  final WorkService _service = WorkService();
  final TextEditingController _note = TextEditingController();
  final List<TextEditingController> _points = [TextEditingController()];

  bool _isSending = false;
  String? _error;

  SeekerApplicationModel get _application => widget.application;

  int get _number => _application.revisionsUsed + 1;
  bool get _isLast => _application.nextRevisionIsLast;

  /// The request will extend the deadline.
  bool get _willExtend {
    final due = widget.dueAt;
    if (due == null) return false;
    return due.difference(DateTime.now()) < WorkRules.extensionThreshold;
  }

  @override
  void initState() {
    super.initState();
    _note.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _note.dispose();
    for (final c in _points) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _pointTexts => _points.map((c) => c.text).toList();

  void _addPoint() {
    if (_points.length >= WorkRules.maxRevisionPoints) return;
    setState(() => _points.add(TextEditingController()));
  }

  void _removePoint(int index) {
    if (_points.length == 1) {
      _points.first.clear();
      setState(() {});
      return;
    }
    final removed = _points.removeAt(index);
    removed.dispose();
    setState(() {});
  }

  Future<void> _send() async {
    final problem = WorkService.validateRevision(
      isLast: _isLast,
      note: _note.text,
      points: _pointTexts,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _isSending = true;
      _error = null;
    });
    try {
      final result = await _service.requestRevision(
        applicationId: _application.id,
        note: _note.text,
        points: _pointTexts,
      );
      if (!mounted) return;
      Navigator.pop(context, result);
    } on WorkException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
          child: Column(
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
              const SizedBox(height: 16),
              Text(
                _isLast ? 'التعديل الأخير' : 'طلب تعديل',
                style: AppTextStyles.titleBold,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                _isLast
                    ? WorkLabels.revisionOf(_number, _application.maxRevisions)                    : '${WorkLabels.revisionOf(_number, _application.maxRevisions)} · '
                          '${WorkLabels.revisionsLeft(_application.maxRevisions - _number)} بعده',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              if (_isLast) ..._lastRevisionFields() else ..._noteField(),
              const SizedBox(height: 14),
              _info(
                'يُرسَل طلبك في المحادثة وتُفتح لمناقشته، ثم تُغلق فور رفع '
                'النسخة الجديدة.',
                Icons.chat_bubble_outline,
              ),
              if (_willExtend) ...[
                const SizedBox(height: 8),
                _info(
                  'المتبقي على الموعد أقل من '
                  '${WorkRules.extensionThreshold.inHours} ساعات، فيُمدَّد '
                  'تلقائيًا ${WorkRules.extensionLength.inHours} ساعة من الآن '
                  'ليتمكن الباحث من التعديل.',
                  Icons.update_rounded,
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _isSending ? null : _send,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isLast
                      ? AppColors.peach
                      : AppColors.primaryBlue,
                ),
                child: _isSending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : Text(_isLast ? 'إرسال التعديل الأخير' : 'إرسال طلب التعديل'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _isSending ? null : () => Navigator.pop(context),
                child: const Text('رجوع'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _noteField() {
    final length = _note.text.trim().length;
    return [
      Text('ما الذي تريد تعديله؟', style: AppTextStyles.labelBold),
      const SizedBox(height: 4),
      Text(
        'اكتب التعديل المطلوب بوضوح ليعرف الباحث ما ينقص بالضبط.',
        style: AppTextStyles.caption,
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _note,
        minLines: 4,
        maxLines: 8,
        enabled: !_isSending,
        decoration: InputDecoration(
          hintText: 'مثال: كبّر خط العنوان، واجعل لون الخلفية مطابقًا لهوية الجهة.',
          filled: true,
          fillColor: AppColors.backgroundBlue,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      const SizedBox(height: 4),
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Text(
          '$length / ${WorkRules.maxRevisionNoteLength}',
          style: AppTextStyles.caption.copyWith(
            color: length > WorkRules.maxRevisionNoteLength
                ? AppColors.error
                : AppColors.grey,
          ),
        ),
      ),
    ];
  }

  List<Widget> _lastRevisionFields() {
    return [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.peach.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.peach),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'بعد هذا التعديل يُعتمد العمل تلقائيًا مع النسخة القادمة. حدّد '
                'ما ينقص بدقة في نقاط ليعرف الباحث المطلوب بالضبط.',
                style: AppTextStyles.bodySmall,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Text(
        'ما الذي ينقص؟ * (نقطة واحدة على الأقل)',
        style: AppTextStyles.labelBold,
      ),
      const SizedBox(height: 10),
      for (var i = 0; i < _points.length; i++) ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(top: 10),
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.honey,
                shape: BoxShape.circle,
              ),
              child: Text('${i + 1}', style: AppTextStyles.captionBold),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _points[i],
                enabled: !_isSending,
                maxLength: WorkRules.maxRevisionPointLength,
                decoration: InputDecoration(
                  hintText: i == 0
                      ? 'مثال: العنوان ما زال أصغر من المطلوب'
                      : 'اكتب نقطة أخرى…',
                  counterText: '',
                  filled: true,
                  fillColor: AppColors.backgroundBlue,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'حذف النقطة',
              onPressed: _isSending ? null : () => _removePoint(i),
              icon: const Icon(Icons.close_rounded, color: AppColors.grey),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
      if (_points.length < WorkRules.maxRevisionPoints)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: _isSending ? null : _addPoint,
            icon: const Icon(Icons.add_rounded),
            label: const Text('إضافة نقطة'),
          ),
        ),
    ];
  }

  Widget _info(String text, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primaryBlue),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: AppTextStyles.bodySmall)),
      ],
    );
  }
}

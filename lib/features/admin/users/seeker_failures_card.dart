import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/honey_section_card.dart';
import '../../../services/suspension_service.dart';
import '../../seeker/models/seeker_application_model.dart';
import '../../work/work_rules.dart';

/// Admin -- a Seeker's missed deadlines. Three suspend the account
/// («تكرار عدم التسليم في الموعد»); if the Seeker proves an excuse (by
/// mail from the suspension screen), the Admin forgives the latest one
/// here and the account works again.
class SeekerFailuresCard extends StatefulWidget {
  const SeekerFailuresCard({super.key, required this.seekerId});

  final String seekerId;

  @override
  State<SeekerFailuresCard> createState() => _SeekerFailuresCardState();
}

class _SeekerFailuresCardState extends State<SeekerFailuresCard> {
  final SuspensionService _service = SuspensionService();
  List<SeekerApplicationModel>? _failures;
  bool _isWorking = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _service.countedFailures(widget.seekerId);
      if (mounted) setState(() => _failures = list);
    } catch (_) {
      if (mounted) setState(() => _failures = const []);
    }
  }

  Future<void> _excuseLatest() async {
    final latest = _failures?.firstOrNull;
    if (latest == null) return;
    final confirmed = await AppConfirmDialog.show(
      context,
      title: 'إسقاط آخر إخفاق',
      message:
          'ثبت عذر الباحث؟ لن يُحتسب هذا الإخفاق، وإن قلّ العدد عن '
          '${WorkRules.failuresToSuspend} يُرفع الإيقاف عند دخوله التالي.',
      confirmLabel: 'إسقاط الإخفاق',
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isWorking = true);
    try {
      await _service.excuseFailure(latest.id);
      if (!mounted) return;
      AppMessageDialog.success(context, title: 'أُسقط الإخفاق');
      await _load();
    } catch (_) {
      if (!mounted) return;
      AppMessageDialog.error(
        context,
        title: 'تعذر الحفظ',
        message: 'تحقق من الاتصال ثم حاول مرة أخرى.',
      );
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final failures = _failures;
    if (failures == null) return const SizedBox.shrink();
    final count = failures.length;
    final suspended = count >= WorkRules.failuresToSuspend;
    // Same white section card as «معلومات الحساب»; the icon and the count
    // turn red once the missed deadlines have suspended the account.
    return HoneySectionCard(
      title: 'الإخفاقات في التسليم',
      icon: Icons.event_busy_outlined,
      isError: suspended,
      trailing: Text(
        '$count من ${WorkRules.failuresToSuspend}',
        style: AppTextStyles.labelBold.copyWith(
          color: suspended ? AppColors.error : AppColors.textBrown,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            suspended
                ? 'الحساب موقوف بسبب تكرار عدم التسليم في الموعد.'
                : 'عند ${WorkRules.failuresToSuspend} إخفاقات يتوقف الحساب تلقائيًا.',
            style: AppTextStyles.caption,
          ),
          if (count > 0) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _isWorking ? null : _excuseLatest,
              child: const Text('إسقاط آخر إخفاق (عذر مقبول)'),
            ),
          ],
        ],
      ),
    );
  }
}

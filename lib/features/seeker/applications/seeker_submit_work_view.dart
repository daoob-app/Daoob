import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/honey_section_card.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/tip_box.dart';
import '../../../services/file_service.dart';
import '../../../services/watermark_service.dart';
import '../../../services/work_service.dart';
import '../../provider/models/provider_opportunity_model.dart';
import '../../work/work_rules.dart';
import '../../work/work_submission_model.dart';
import '../../work/work_widgets.dart';
import '../models/seeker_application_model.dart';

/// Seeker -- «تسليم العمل» / «رفع النسخة الثانية».
///
/// Available from the moment of acceptance (no permission needed), and
/// again after each revision request, until the deadline. A version is:
///   - up to [WorkRules.maxImages] images of the work itself (JPG/PNG,
///     up to [WorkRules.maxImageBytes] each). Until the work is approved
///     the Provider sees them with a watermark; approving opens them
///     without it.
///   - up to [WorkRules.maxLinks] links to the original files, locked
///     for the Provider until approval.
///   - an optional note.
/// Sending closes the chat until the Provider decides.
///
/// Pops `true` once delivered.
class SeekerSubmitWorkView extends StatefulWidget {
  const SeekerSubmitWorkView({
    super.key,
    required this.applicationId,
    this.opportunity,
  });

  final String applicationId;
  final ProviderOpportunityModel? opportunity;

  @override
  State<SeekerSubmitWorkView> createState() => _SeekerSubmitWorkViewState();
}

class _PickedImage {
  const _PickedImage({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

class _SeekerSubmitWorkViewState extends State<SeekerSubmitWorkView> {
  final WorkService _work = WorkService();
  final TextEditingController _linkController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  final List<String> _links = [];
  final List<_PickedImage> _images = [];

  SeekerApplicationModel? _application;
  bool _isChecking = true;
  String? _blockedReason;

  String? _linkError;
  String? _imageError;
  String? _formError;
  bool _isPickingImage = false;
  bool _isSubmitting = false;
  String _progress = '';

  @override
  void initState() {
    super.initState();
    _noteController.addListener(() => setState(() {}));
    _check();
  }

  @override
  void dispose() {
    _linkController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  /// Reads the application fresh: the button that opened this screen
  /// may be stale (already delivered, deadline passed...).
  Future<void> _check() async {
    SeekerApplicationModel? application;
    try {
      application = await _work.settle(widget.applicationId) ??
          await _work.getApplication(widget.applicationId);
    } catch (_) {
      // Shown below as «تعذر التحقق»; the server checks again anyway.
    }
    if (!mounted) return;

    String? blocked;
    if (application == null) {
      blocked = WorkMessages.applicationGone;
    } else if (!application.isAccepted) {
      blocked = WorkMessages.notAccepted;
    } else if (application.isDisputeOpen) {
      blocked = WorkMessages.disputeOpen;
    } else {
      switch (application.stageAt(
        opportunityDeadline: widget.opportunity?.deadline,
      )) {
        case WorkStage.submitted:
          blocked = WorkMessages.alreadyWaitingReview;
        case WorkStage.approved:
          blocked = WorkMessages.alreadyApproved;
        case WorkStage.failed:
          blocked = WorkMessages.deadlinePassed;
      }
    }

    setState(() {
      _application = application;
      _blockedReason = blocked;
      _isChecking = false;
    });
  }

  int get _version => (_application?.version ?? 0) + 1;
  bool get _isFinal => _application?.nextDeliveryIsFinal ?? false;
  DateTime? get _due => _application?.dueOr(widget.opportunity?.deadline);

  void _addLink() {
    final text = _linkController.text.trim();
    if (!WorkService.isValidLink(text)) {
      setState(() => _linkError = 'أدخل رابطًا صحيحًا يبدأ بـ https://');
      return;
    }
    if (_links.contains(text)) {
      setState(() => _linkError = 'هذا الرابط مضاف مسبقًا.');
      return;
    }
    if (_links.length >= WorkRules.maxLinks) {
      setState(() => _linkError = WorkMessages.tooManyLinks);
      return;
    }
    setState(() {
      _links.add(text);
      _linkController.clear();
      _linkError = null;
      _formError = null;
    });
  }

  Future<void> _pickImage() async {
    if (_images.length >= WorkRules.maxImages) {
      setState(() => _imageError = WorkMessages.tooManyImages);
      return;
    }
    setState(() => _isPickingImage = true);
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2000,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      final typeError = FileService.validateFileType(File(picked.path));
      if (typeError != null) {
        setState(() => _imageError = typeError);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > WorkRules.maxImageBytes) {
        setState(
          () => _imageError =
              '${WorkMessages.imageTooLarge}، اختر صورة أصغر أو اضغطها قبل الرفع.',
        );
        return;
      }
      setState(() {
        _images.add(_PickedImage(bytes: bytes, name: picked.name));
        _imageError = null;
        _formError = null;
      });
    } catch (_) {
      if (mounted) setState(() => _imageError = WorkMessages.imageUnreadable);
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  Future<void> _submit() async {
    if (_links.isEmpty && _images.isEmpty) {
      setState(() => _formError = WorkMessages.deliveryEmpty);
      return;
    }
    if (_linkController.text.trim().isNotEmpty) {
      // A link typed but never added is easy to lose.
      setState(
        () => _formError =
            'اضغط + لإضافة الرابط المكتوب، أو امسحه قبل الإرسال.',
      );
      return;
    }
    if (_noteController.text.trim().length > WorkRules.maxNoteLength) {
      setState(() => _formError = WorkMessages.noteTooLong);
      return;
    }

    final confirmed = await AppConfirmDialog.show(
      context,
      title: _isFinal ? 'تسليم النسخة الأخيرة' : 'تأكيد التسليم',
      message: _isFinal
          ? 'هذه النسخة بعد التعديل الأخير، فيُعتمد العمل تلقائيًا فور إرسالها '
                'ويُضاف المبلغ إلى محفظتك. لا يمكن تغييرها بعد الإرسال.'
          : 'بعد الإرسال تُغلق المحادثة حتى يراجع مقدم الفرصة العمل، وتُعرض '
                'الصور له بعلامة مائية، وتبقى الروابط مقفلة حتى الاعتماد. '
                'لا يمكن تغيير هذه النسخة بعد إرسالها.',
      confirmLabel: 'إرسال التسليم',
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isSubmitting = true;
      _formError = null;
      _progress = 'جارٍ تجهيز المعاينات…';
    });

    try {
      final previews = <Uint8List>[];
      for (final image in _images) {
        try {
          previews.add(await WatermarkService.makePreview(image.bytes));
        } catch (_) {
          throw const WorkException(WorkMessages.imageUnreadable);
        }
      }
      if (!mounted) return;
      setState(() => _progress = 'جارٍ رفع التسليم…');

      final result = await _work.submitWork(
        applicationId: widget.applicationId,
        delivery: WorkDelivery(
          links: List.of(_links),
          originals: _images.map((i) => i.bytes).toList(),
          previews: previews,
          note: _noteController.text.trim(),
        ),
      );
      if (!mounted) return;

      AppMessageDialog.success(
        context,
        title: result.approved ? 'اعتُمد العمل تلقائيًا' : 'تم تسليم العمل',
        message: result.approved
            ? 'وصلت النسخة الأخيرة، فاعتُمد العمل وأُضيف المبلغ إلى محفظتك.'
            : 'وصلت ${WorkLabels.version(result.version)} إلى مقدم الفرصة. '
                  'إن لم يراجعها خلال ${WorkRules.reviewWindow.inDays} أيام '
                  'تُعتمد تلقائيًا.',
        autoClose: const Duration(seconds: 4),
      );
      Navigator.pop(context, true);
    } on WorkException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      AppMessageDialog.error(
        context,
        title: 'تعذر تسليم العمل',
        message: e.message,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isChecking || _blockedReason != null || _version == 1
        ? 'تسليم العمل'
        : 'رفع ${WorkLabels.version(_version)}';
    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        // Same as the rounded edge of the app bar (no white band).
        backgroundColor: const Color(0xFFF5F9FF),
        appBar: HoneycombAppBar(title: title),
        body: _isChecking
            ? const Center(child: CircularProgressIndicator())
            : (_blockedReason != null ? _blocked() : _form()),
      ),
    );
  }

  Widget _blocked() {
    return StateMessageView(
      imageAsset: 'assets/images/character/bee_hands_on_hips.png',
      title: 'لا يمكن التسليم الآن',
      message: _blockedReason!,
      action: ElevatedButton(
        // true: the screen behind refreshes and hides the button.
        onPressed: () => Navigator.pop(context, true),
        child: const Text('رجوع'),
      ),
    );
  }

  /// «2/6» next to a section title.
  Widget _countChip(int count, int max) {
    final full = count >= max;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: full
            ? AppColors.successLight
            : AppColors.backgroundBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$count/$max',
        style: AppTextStyles.captionBold.copyWith(
          color: full ? AppColors.successDark : AppColors.primaryBlue,
        ),
      ),
    );
  }

  /// Small grey line with an icon, under a section title.
  Widget _hint(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: AppColors.grey),
        ),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: AppTextStyles.bodySmall)),
      ],
    );
  }

  Widget _errorLine(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 16, color: AppColors.error),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  /// Blue hero card: version, opportunity title and time left.
  Widget _header() {
    final due = _due;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppDecorations.heroCard(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  WorkLabels.version(_version),
                  style: AppTextStyles.captionBold.copyWith(
                    color: AppColors.white,
                  ),
                ),
              ),
              if (_isFinal) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.honey,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'النسخة الأخيرة',
                    style: AppTextStyles.captionBold.copyWith(
                      color: AppColors.textBrown,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            widget.opportunity?.title ?? '',
            style: AppTextStyles.subheadingBold.copyWith(
              color: AppColors.white,
            ),
          ),
          if (due != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.schedule_rounded,
                      size: 20, color: AppColors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'الموعد ${formatWorkDateTime(due)}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                  ),
                  Text(
                    'يتبقّى ${WorkClock.remaining(due.difference(DateTime.now()))}',
                    style: AppTextStyles.captionBold.copyWith(
                      color: AppColors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _imageTile(_PickedImage image) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.memory(image.bytes, fit: BoxFit.cover),
        ),
        PositionedDirectional(
          top: 6,
          start: 6,
          child: Material(
            color: AppColors.white,
            shape: const CircleBorder(),
            elevation: 1,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _isSubmitting
                  ? null
                  : () => setState(() => _images.remove(image)),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.close_rounded,
                    size: 16, color: AppColors.error),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _addImageTile() {
    final disabled = _isSubmitting || _isPickingImage;
    return Material(
      color: AppColors.backgroundBlue.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: disabled ? null : _pickImage,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.primaryBlue.withValues(alpha: 0.45),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _isPickingImage
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_photo_alternate_outlined,
                      size: 28, color: AppColors.primaryBlue),
              const SizedBox(height: 6),
              Text(
                'إضافة صورة',
                style: AppTextStyles.captionBold.copyWith(
                  color: AppColors.primaryBlue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _linkTile(String link) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 4, 6),
      decoration: BoxDecoration(
        color: AppColors.backgroundBlue.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.link_rounded,
                size: 20, color: AppColors.primaryBlue),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              link,
              textDirection: TextDirection.ltr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textBrown,
              ),
            ),
          ),
          IconButton(
            tooltip: 'حذف الرابط',
            icon: const Icon(Icons.delete_outline_rounded,
                color: AppColors.error, size: 20),
            onPressed:
                _isSubmitting ? null : () => setState(() => _links.remove(link)),
          ),
        ],
      ),
    );
  }

  Widget _form() {
    final noteLength = _noteController.text.trim().length;
    final noteTooLong = noteLength > WorkRules.maxNoteLength;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(),
          const SizedBox(height: 16),

          // The work's images
          HoneySectionCard(
            title: 'صور العمل',
            icon: Icons.photo_library_outlined,
            trailing: _countChip(_images.length, WorkRules.maxImages),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _hint(
                  Icons.lock_outline_rounded,
                  'JPG أو PNG · حتى ${WorkRules.maxImageBytes ~/ 1024} كيلوبايت '
                  'للصورة. يراها مقدم الفرصة بعلامة مائية، وتُفتح له بدونها '
                  'بعد اعتماد العمل.',
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  children: [
                    for (final image in _images) _imageTile(image),
                    if (_images.length < WorkRules.maxImages) _addImageTile(),
                  ],
                ),
                if (_imageError != null) _errorLine(_imageError!),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Links to the original files
          HoneySectionCard(
            title: 'روابط الملفات الأصلية',
            icon: Icons.link_rounded,
            trailing: _countChip(_links.length, WorkRules.maxLinks),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _hint(
                  Icons.lock_outline_rounded,
                  'مثل Google Drive أو Behance أو GitHub. تبقى مقفلة عند مقدم '
                  'الفرصة حتى يعتمد العمل. تأكد أن الرابط مفتوح للمشاهدة.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _linkController,
                  keyboardType: TextInputType.url,
                  textDirection: TextDirection.ltr,
                  enabled: !_isSubmitting && _links.length < WorkRules.maxLinks,
                  onSubmitted: (_) => _addLink(),
                  decoration: InputDecoration(
                    hintText: 'https://',
                    errorText: _linkError,
                    prefixIcon: const Icon(Icons.public_rounded,
                        color: AppColors.grey),
                    suffixIcon: IconButton(
                      tooltip: 'إضافة الرابط',
                      icon: const Icon(
                        Icons.add_circle_rounded,
                        color: AppColors.primaryBlue,
                      ),
                      onPressed: _isSubmitting ? null : _addLink,
                    ),
                  ),
                ),
                for (final link in _links) _linkTile(link),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Note
          HoneySectionCard(
            title: 'ملاحظة لمقدم الفرصة',
            icon: Icons.edit_note_rounded,
            trailing: Text('اختياري', style: AppTextStyles.caption),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _noteController,
                  enabled: !_isSubmitting,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    hintText:
                        'مثال: نفّذت التعديل المطلوب على العنوان والألوان.',
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    '$noteLength / ${WorkRules.maxNoteLength}',
                    style: AppTextStyles.caption.copyWith(
                      color: noteTooLong ? AppColors.error : AppColors.grey,
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (_formError != null) _errorLine(_formError!),

          const SizedBox(height: 14),
          TipBox(
            _isFinal
                ? 'هذه النسخة الأخيرة المسموحة، ويُعتمد العمل تلقائيًا عند تسليمها.'
                : 'بعد الإرسال تُغلق المحادثة حتى يراجع مقدم الفرصة عملك.',
            icon: Icons.info_outline_rounded,
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              onPressed: _isSubmitting ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                _isSubmitting
                    ? _progress
                    : (_isFinal ? 'إرسال النسخة الأخيرة' : 'إرسال التسليم'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
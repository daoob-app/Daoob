import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';

/// Provider edit -- the company bio or the professional background on its
/// own page. Pops with the new text once it passes validation; going back
/// changes nothing.
class ProviderBackgroundView extends StatefulWidget {
  const ProviderBackgroundView({
    super.key,
    required this.isCompany,
    required this.initialText,
    required this.validate,
    required this.maxLength,
  });

  final bool isCompany;
  final String initialText;
  final String? Function(String?) validate;
  final int maxLength;

  @override
  State<ProviderBackgroundView> createState() => _ProviderBackgroundViewState();
}

class _ProviderBackgroundViewState extends State<ProviderBackgroundView> {
  late final TextEditingController _textController = TextEditingController(
    text: widget.initialText,
  );
  String? _error;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  int get _charsLeft => widget.maxLength - _textController.text.trim().length;

  void _confirm() {
    final error = widget.validate(_textController.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _textController.text);
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isCompany ? 'نبذة عن الشركة' : 'الخلفية المهنية';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F9FF),
        appBar: HoneycombAppBar(title: title),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: AppColors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 16,
                offset: Offset(0, -4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _confirm,
              child: const Text('تأكيد'),
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x12000000),
                    blurRadius: 10,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 20,
                        decoration: BoxDecoration(
                          color: AppColors.honey,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        title,
                        style: AppTextStyles.subheading.copyWith(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _textController,
                    maxLines: 6,
                    onChanged: (_) => setState(() => _error = null),
                    decoration: InputDecoration(
                      hintText: widget.isCompany
                          ? 'نبذة قصيرة عن الشركة وخدماتها...'
                          : 'نبذة قصيرة عن مسارك المهني وأهم المشاريع...',
                      errorText: _error,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      '$_charsLeft',
                      style: AppTextStyles.caption.copyWith(
                        color: _charsLeft < 0
                            ? AppColors.error
                            : AppColors.grey,
                      ),
                    ),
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

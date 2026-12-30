import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Full-screen view of a Provider's submitted verification document
/// (credentials for an Expert, or an older Company registration image),
/// with pinch-to-zoom so the Admin can read small print.
///
/// Dark on purpose: a document reads best against a neutral dark
/// ground, with none of the app's own colours competing with it. The
/// title and the close button are white for the same reason.
///
/// Shows the image bytes the review screen already decoded -- no extra
/// Firestore read.
class AdminDocumentViewerView extends StatelessWidget {
  const AdminDocumentViewerView({
    super.key,
    required this.title,
    required this.bytes,
  });

  /// Shown at the top: «الشهادة» or «السجل التجاري».
  final String title;

  final Uint8List bytes;

  /// The dark ground behind the document.
  static const Color _background = Color(0xFF171313);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Column(
          children: [
            // Toolbar: close on the start side (right in RTL), the
            // title centred, and an equal empty box on the other side
            // so the title stays exactly in the middle.
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Row(
                children: [
                  _CloseButton(onPressed: () => Navigator.pop(context)),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.titleBold.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),

            Expanded(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    // A corrupt file must not leave a black screen with
                    // no explanation.
                    errorBuilder: (context, error, stackTrace) => Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.broken_image_outlined,
                            size: 56,
                            color: AppColors.white,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'تعذر عرض المستند',
                            style: AppTextStyles.titleBold.copyWith(
                              color: AppColors.white,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'الملف المرفوع تالف أو بصيغة غير مدعومة.',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.white.withValues(alpha: 0.75),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Text(
                'يمكن التكبير والتصغير بإصبعين',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.white.withValues(alpha: 0.7),
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White circular ✕: the dark-screen counterpart of AppBackButton.
class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white.withValues(alpha: 0.16),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: 'إغلاق',
        icon: const Icon(Icons.close_rounded, color: AppColors.white, size: 22),
        onPressed: onPressed,
      ),
    );
  }
}

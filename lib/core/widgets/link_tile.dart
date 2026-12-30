import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'app_message_dialog.dart';

/// One delivered link as a card: the site name, the full address, and
/// two actions — open it in the browser (or the app that owns it, e.g.
/// Google Drive) and copy it.
///
/// A link that isn't a valid http/https address (e.g. typed with
/// backslashes) can't be opened, so the open button is disabled and a
/// short note says why; it can still be copied.
class LinkTile extends StatelessWidget {
  const LinkTile(this.link, {super.key});

  final String link;

  /// The parsed address, or null when it can't be opened.
  Uri? get _uri {
    final uri = Uri.tryParse(link.trim());
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (uri.host.isEmpty) return null;
    return uri;
  }

  Future<void> _open(BuildContext context, Uri uri) async {
    bool opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened && context.mounted) {
      await AppMessageDialog.error(
        context,
        title: 'تعذر فتح الرابط',
        message: 'يمكن نسخ الرابط وفتحه من المتصفح.',
      );
    }
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: link.trim()));
    if (!context.mounted) return;
    await AppMessageDialog.success(
      context,
      title: 'تم نسخ الرابط',
      autoClose: const Duration(milliseconds: 1200),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uri = _uri;
    final host = uri?.host.replaceFirst(RegExp(r'^www\.'), '');

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.backgroundBlue,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Icon(
              uri == null ? Icons.link_off_rounded : Icons.link_rounded,
              color: uri == null ? AppColors.grey : AppColors.primaryBlue,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  host ?? 'رابط غير صالح',
                  style: AppTextStyles.labelBold,
                  textDirection: host == null ? null : TextDirection.ltr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  link.trim(),
                  style: AppTextStyles.caption,
                  textDirection: TextDirection.ltr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (uri == null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'لا يمكن فتحه، يمكن نسخه فقط',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'نسخ الرابط',
            onPressed: () => _copy(context),
            icon: const Icon(Icons.copy_rounded, size: 20),
            color: AppColors.textBrown,
          ),
          FilledButton.icon(
            onPressed: uri == null ? null : () => _open(context, uri),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 17),
            label: const Text('فتح'),
          ),
        ],
      ),
    );
  }
}

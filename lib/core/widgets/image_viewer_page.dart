import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'app_message_dialog.dart';

/// Full-screen viewer for in-memory images (the Base64 work uploads):
/// pinch or double-tap to zoom, swipe between images, and save the
/// current one to the phone's gallery.
class ImageViewerPage extends StatefulWidget {
  const ImageViewerPage({
    super.key,
    required this.images,
    this.initialIndex = 0,
    this.allowSave = true,
  });

  final List<Uint8List> images;
  final int initialIndex;

  /// False for watermarked previews: zoom only, no saving (the original
  /// opens after approval).
  final bool allowSave;

  /// Opens the viewer on top of the current screen.
  static Future<void> open(
    BuildContext context, {
    required List<Uint8List> images,
    int initialIndex = 0,
    bool allowSave = true,
  }) {
    if (images.isEmpty) return Future.value();
    return Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            ImageViewerPage(
              images: images,
              initialIndex: initialIndex,
              allowSave: allowSave,
            ),
      ),
    );
  }

  @override
  State<ImageViewerPage> createState() => _ImageViewerPageState();
}

class _ImageViewerPageState extends State<ImageViewerPage> {
  late final PageController _pageController =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  /// One controller per page so a double tap zooms only the image shown.
  late final List<TransformationController> _zoom = List.generate(
    widget.images.length,
    (_) => TransformationController(),
  );

  bool _isZoomed = false;
  bool _isSaving = false;
  TapDownDetails? _doubleTapDetails;

  @override
  void dispose() {
    _pageController.dispose();
    for (final controller in _zoom) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onDoubleTap() {
    final controller = _zoom[_index];
    if (controller.value != Matrix4.identity()) {
      controller.value = Matrix4.identity();
      setState(() => _isZoomed = false);
      return;
    }
    final position = _doubleTapDetails?.localPosition ?? Offset.zero;
    const scale = 2.5;
    // Zoom in around the point that was tapped.
    controller.value = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(
        -position.dx * (scale - 1),
        -position.dy * (scale - 1),
        0,
      );
    setState(() => _isZoomed = true);
  }

  /// Saves the image shown to the phone's gallery, then shows the app's
  /// own message (AppMessageDialog), never a system or package one.
  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    bool saved = false;
    bool accessDenied = false;

    try {
      if (!await Gal.hasAccess()) {
        await Gal.requestAccess();
      }
      await Gal.putImageBytes(widget.images[_index]);
      saved = true;
    } on GalException catch (e) {
      accessDenied = e.type == GalExceptionType.accessDenied;
    } catch (_) {
      saved = false;
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (saved) {
      await AppMessageDialog.success(
        context,
        title: 'تم حفظ الصورة',
        message: 'تجد الصورة الآن في معرض الصور على جهازك.',
      );
    } else if (accessDenied) {
      await AppMessageDialog.error(
        context,
        title: 'لا توجد صلاحية للوصول إلى الصور',
        message: 'يرجى السماح للتطبيق بالوصول إلى الصور من إعدادات الجهاز، ثم المحاولة مرة أخرى.',
      );
    } else {
      await AppMessageDialog.error(
        context,
        title: 'تعذر حفظ الصورة',
        message: 'يرجى المحاولة مرة أخرى.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.images.length;

    return Scaffold(
      backgroundColor: AppColors.black,
      appBar: AppBar(
        backgroundColor: AppColors.black,
        foregroundColor: AppColors.white,
        iconTheme: const IconThemeData(color: AppColors.white),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: count > 1
            ? Text(
                '${_index + 1} / $count',
                style: AppTextStyles.titleBold.copyWith(color: AppColors.white),
              )
            : null,
        actions: [
          if (widget.allowSave)
          IconButton(
            tooltip: 'حفظ الصورة',
            onPressed: _isSaving ? null : _save,
            icon: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: AppColors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.download_rounded, color: AppColors.white),
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pageController,
        // Swiping to the next image is off while zoomed, so panning a
        // zoomed image doesn't flip the page.
        physics: _isZoomed
            ? const NeverScrollableScrollPhysics()
            : const PageScrollPhysics(),
        itemCount: count,
        onPageChanged: (value) {
          _zoom[_index].value = Matrix4.identity();
          setState(() {
            _index = value;
            _isZoomed = false;
          });
        },
        itemBuilder: (context, index) {
          return GestureDetector(
            onDoubleTapDown: (details) => _doubleTapDetails = details,
            onDoubleTap: _onDoubleTap,
            child: InteractiveViewer(
              transformationController: _zoom[index],
              minScale: 1,
              maxScale: 5,
              onInteractionEnd: (_) {
                final zoomed =
                    _zoom[index].value.getMaxScaleOnAxis() > 1.01;
                if (zoomed != _isZoomed) setState(() => _isZoomed = zoomed);
              },
              child: Center(
                child: Image.memory(
                  widget.images[index],
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.broken_image_outlined,
                    color: AppColors.white,
                    size: 48,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

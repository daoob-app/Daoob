import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The delivered preview has a dark band at the bottom with
/// «دؤوب · معاينة — تُفتح النسخة الأصلية بعد الاعتماد». It is useful to
/// the Provider before approving, but not in a portfolio, so it is cut
/// off when the picture is shown.
class PortfolioPreview {
  PortfolioPreview._();

  static final Map<String, Future<Uint8List>> _cache = {};

  static String _key(Uint8List b) {
    var sum = 0;
    final step = b.length ~/ 64 + 1;
    for (var i = 0; i < b.length; i += step) {
      sum = (sum * 31 + b[i]) & 0x7fffffff;
    }
    return '${b.length}-$sum';
  }

  static Future<Uint8List> clean(Uint8List bytes) =>
      _cache.putIfAbsent(_key(bytes), () => _crop(bytes));

  static Future<Uint8List> _crop(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      final w = image.width;
      final h = image.height;
      // Same size rule as the watermark that drew the band.
      final band = (h * 0.09).clamp(28.0, 64.0).round();
      final keep = h - band;
      if (keep < h * 0.5) return bytes;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final area = Rect.fromLTWH(0, 0, w.toDouble(), keep.toDouble());
      canvas.drawImageRect(image, area, area, Paint());
      final cropped = await recorder.endRecording().toImage(w, keep);
      final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List() ?? bytes;
    } catch (_) {
      return bytes;
    }
  }
}

/// A portfolio picture without the preview band.
class PortfolioImage extends StatelessWidget {
  const PortfolioImage({
    super.key,
    required this.bytes,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  final Uint8List bytes;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: PortfolioPreview.clean(bytes),
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) {
          return SizedBox(
            width: width,
            height: height,
            child: const ColoredBox(color: AppColors.backgroundBlue),
          );
        }
        return Image.memory(data, width: width, height: height, fit: fit);
      },
    );
  }
}
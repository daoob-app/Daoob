import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

/// Makes the preview of a delivered image that the Provider sees before
/// approving: smaller, lower quality, and covered with «دؤوب · معاينة».
///
/// Done on the Seeker's phone before upload, so the Provider's phone
/// never receives the clean image until the work is approved (the
/// original is stored separately and the rules lock it). Firebase
/// Storage needs the paid plan, so both are Base64 in Firestore.
class WatermarkService {
  WatermarkService._();

  static const String mark = 'دؤوب · معاينة';

  /// Width of the preview: enough to judge the work, too small to use it.
  static const int previewWidth = 640;
  static const int jpegQuality = 40;

  /// Up to six previews share one Firestore document (1 MB, and Base64
  /// adds a third), so each stays under this.
  static const int maxPreviewBytes = 110 * 1024;

  /// Returns the watermarked JPEG preview of [original] (JPG or PNG).
  /// Throws if the image cannot be read.
  static Future<Uint8List> makePreview(Uint8List original) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(original);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final targetWidth = math.min(descriptor.width, previewWidth);
    final codec = await descriptor.instantiateCodec(targetWidth: targetWidth);
    final frame = await codec.getNextFrame();
    final source = frame.image;
    final pixelWidth = source.width;
    final pixelHeight = source.height;

    final width = pixelWidth.toDouble();
    final height = pixelHeight.toDouble();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    canvas.drawImage(source, Offset.zero, Paint());

    // A light veil, so the picture reads as a preview at a glance.
    canvas.drawRect(
      Offset.zero & Size(width, height),
      Paint()..color = const Color(0x26FFFFFF),
    );

    _drawTiledMark(canvas, width, height);
    _drawBand(canvas, width, height);

    final picture = recorder.endRecording();
    final rendered = await picture.toImage(pixelWidth, pixelHeight);
    final raw = await rendered.toByteData(format: ui.ImageByteFormat.rawRgba);

    picture.dispose();
    source.dispose();
    rendered.dispose();
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();

    if (raw == null) {
      throw StateError('watermark: no pixels');
    }

    final image = img.Image.fromBytes(
      width: pixelWidth,
      height: pixelHeight,
      bytes: raw.buffer,
      bytesOffset: raw.offsetInBytes,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
    var jpeg = img.encodeJpg(image, quality: jpegQuality);
    // A busy picture can still be heavy: lower the quality, then the
    // size, until it fits.
    var quality = jpegQuality;
    var current = image;
    while (jpeg.length > maxPreviewBytes) {
      if (quality > 20) {
        quality -= 10;
      } else {
        current = img.copyResize(current, width: (current.width * 0.8).round());
      }
      jpeg = img.encodeJpg(current, quality: quality);
    }
    return Uint8List.fromList(jpeg);
  }

  /// «دؤوب · معاينة» repeated diagonally over the whole image, so it
  /// cannot be cropped out.
  static void _drawTiledMark(Canvas canvas, double width, double height) {
    final fontSize = (width / 13).clamp(18.0, 52.0);
    final painter = TextPainter(
      text: TextSpan(
        text: mark,
        style: TextStyle(
          color: const Color(0x70FFFFFF),
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          shadows: const [Shadow(color: Color(0x59000000), blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();

    final diagonal = math.sqrt(width * width + height * height);
    final stepX = painter.width + fontSize * 1.6;
    final stepY = painter.height + fontSize * 2.0;

    canvas.save();
    canvas.translate(width / 2, height / 2);
    canvas.rotate(-math.pi / 6);
    var row = 0;
    for (double y = -diagonal / 2; y < diagonal / 2; y += stepY) {
      final shift = row.isOdd ? stepX / 2 : 0.0;
      for (double x = -diagonal / 2 - shift; x < diagonal / 2; x += stepX) {
        painter.paint(canvas, Offset(x, y));
      }
      row++;
    }
    canvas.restore();
    painter.dispose();
  }

  /// A dark band at the bottom with the mark, readable on any picture.
  static void _drawBand(Canvas canvas, double width, double height) {
    final bandHeight = (height * 0.09).clamp(28.0, 64.0);
    canvas.drawRect(
      Rect.fromLTWH(0, height - bandHeight, width, bandHeight),
      Paint()..color = const Color(0x8C000000),
    );
    final painter = TextPainter(
      text: TextSpan(
        text: '$mark — تُفتح النسخة الأصلية بعد الاعتماد',
        style: TextStyle(
          color: Colors.white,
          fontSize: bandHeight * 0.38,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.rtl,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: width - 16);
    painter.paint(
      canvas,
      Offset(
        (width - painter.width) / 2,
        height - bandHeight + (bandHeight - painter.height) / 2,
      ),
    );
    painter.dispose();
  }
}

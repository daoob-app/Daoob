import 'dart:convert';
import 'dart:io';

/// Shared utilities for handling file uploads across the app (currently
/// used for Provider verification documents). Centralizes conversion
/// and validation logic so every screen that handles files uses the
/// same rules, instead of each one reinventing them.
class FileService {
  /// Maximum allowed file size in bytes, before Base64 encoding.
  /// Kept well under Firestore's 1MB document limit, accounting for
  /// the ~33% size increase Base64 encoding adds.
  static const int maxFileSizeBytes = 700 * 1024; // 700 KB

  static const List<String> allowedExtensions = ['jpg', 'jpeg', 'png'];

  /// Converts a file to a Base64 string, for storage directly in
  /// Firestore (avoids needing Firebase Storage / Blaze).
  static String? fileToBase64(File file) {
    try {
      final bytes = file.readAsBytesSync();
      return base64Encode(bytes);
    } catch (e) {
      return null;
    }
  }

  /// Converts a Base64 string back to raw bytes, for displaying the
  /// image (e.g. via Image.memory) -- used later by the Admin review
  /// screen.
  static List<int>? base64ToBytes(String base64String) {
    try {
      return base64Decode(base64String);
    } catch (e) {
      return null;
    }
  }

  /// Validates that a file is within the allowed size limit. Returns
  /// an error message, or null if valid.
  static String? validateFileSize(File file) {
    final sizeInBytes = file.lengthSync();
    if (sizeInBytes > maxFileSizeBytes) {
      final maxSizeKb = (maxFileSizeBytes / 1024).round();
      return 'حجم الملف كبير جداً، الحد الأقصى $maxSizeKb كيلوبايت';
    }
    return null;
  }

  /// Validates that a file's extension is one of the allowed image
  /// types. Returns an error message, or null if valid.
  static String? validateFileType(File file) {
    final extension = file.path.split('.').last.toLowerCase();
    if (!allowedExtensions.contains(extension)) {
      return 'نوع الملف غير مدعوم، الرجاء اختيار صورة (JPG أو PNG)';
    }
    return null;
  }

  /// Runs both validations together. Returns the first error found,
  /// or null if the file passes both checks.
  static String? validateFile(File file) {
    final typeError = validateFileType(file);
    if (typeError != null) return typeError;

    final sizeError = validateFileSize(file);
    if (sizeError != null) return sizeError;

    return null;
  }
}

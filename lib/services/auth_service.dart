import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'push_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // ---------------------------------------------------------------
  // Email / Password (used by Login, and Provider Company/Expert signup)
  // ---------------------------------------------------------------

  Future<User?> login(String email, String password) async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return result.user;
  }

  /// Creates a new account with email/password directly -- used by
  /// Provider registration for Company/Expert (identity is verified via
  /// document review instead of phone OTP, so no phone step is needed).
  /// Also now used by Step 3 after Authentica verifies the phone code.
  Future<User?> createAccount(String email, String password) async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    return result.user;
  }

  Future<void> logout() async {
    // This phone stops getting the group notifications of this account.
    await PushService.stop();
    await _auth.signOut();
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  /// Re-authenticates the signed-in user with [currentPassword], then
  /// sets [newPassword]. Firebase requires this "prove it's really you"
  /// step for sensitive changes like a password update -- otherwise it
  /// throws requires-recent-login if the session isn't fresh.
  /// Returns null on success, or an Arabic error message on failure.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      return 'حدث خطأ، الرجاء تسجيل الدخول مرة أخرى';
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        return 'كلمة المرور الحالية غير صحيحة';
      }
      return messageForError(e);
    } catch (_) {
      return 'حدث خطأ غير متوقع، حاول مرة أخرى';
    }
  }

  /// Re-authenticates the signed-in user with [currentPassword] --
  /// Firebase requires this fresh "prove it's really you" step before
  /// account deletion too, same as changing the password. Throws
  /// FirebaseAuthException on failure (e.g. wrong-password).
  Future<void> reauthenticate(String currentPassword) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw FirebaseAuthException(code: 'user-not-found');
    }
    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
  }

  User? get currentUser => _auth.currentUser;

  Future<String?> getUserRole() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    if (!doc.exists) return null;
    return doc.data()?['role'] as String?;
  }

  /// Checks whether an account with [email] already exists, by querying
  /// Firestore directly (Firebase Auth's own lookup is deliberately
  /// unreliable now for privacy reasons, so we check our own data instead).
  /// Returns true if taken, false if free -- and false (lets them continue)
  /// if the check itself fails, so a flaky connection doesn't block
  /// registration outright.
  Future<bool> isEmailRegistered(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final doc = await FirebaseFirestore.instance
          .collection('emailIndex')
          .doc(normalizedEmail)
          .get();
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------
  // Authentica OTP (replaces Firebase's own phone OTP)
  // ---------------------------------------------------------------

  static const String _authenticaApiKey =
      '\$2y\$10\$j2VRuBDPWmuLtkURapIKqejf0zv.uOrN1qtT6NvS6YQ21kK2tiYOa';
  static const String _authenticaBaseUrl = 'https://api.authentica.sa/api/v2';

  /// Sends an OTP via Authentica to [phoneNumber] (E.164 format, e.g.
  /// "+9665XXXXXXXX"). Returns null on success, or an Arabic error
  /// message on failure.
  Future<String?> sendOtpViaAuthentica(String phoneNumber) async {
    try {
      final response = await http.post(
        Uri.parse('$_authenticaBaseUrl/send-otp'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'X-Authorization': _authenticaApiKey,
        },
        body: jsonEncode({'method': 'sms', 'phone': phoneNumber}),
      );
      if (response.statusCode == 200) return null;
      return 'تعذر إرسال رمز التحقق، حاول مرة أخرى';
    } catch (_) {
      return 'تحقق من اتصالك بالإنترنت';
    }
  }

  /// Verifies the code entered against Authentica. Returns null if
  /// correct, or an Arabic error message if not.
  Future<String?> verifyOtpViaAuthentica({
    required String phoneNumber,
    required String code,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_authenticaBaseUrl/verify-otp'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'X-Authorization': _authenticaApiKey,
        },
        body: jsonEncode({'phone': phoneNumber, 'otp': code}),
      );
      if (response.statusCode == 200) return null;
      return 'رمز التحقق غير صحيح';
    } catch (_) {
      return 'حدث خطأ غير متوقع، حاول مرة أخرى';
    }
  }

  // ---------------------------------------------------------------
  // Shared error mapping
  // ---------------------------------------------------------------

  static String messageForError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'لا يوجد حساب بهذا البريد الإلكتروني';
      case 'wrong-password':
      case 'invalid-credential':
        return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
      case 'invalid-email':
        return 'صيغة البريد الإلكتروني غير صحيحة';
      case 'user-disabled':
        return 'تم تعطيل هذا الحساب';
      case 'too-many-requests':
        return 'محاولات كثيرة جدًا، حاول مرة أخرى لاحقًا';
      case 'network-request-failed':
        return 'تحقق من اتصالك بالإنترنت';
      case 'email-already-in-use':
        return 'هذا البريد الإلكتروني مستخدم بالفعل';
      case 'weak-password':
        return 'كلمة المرور ضعيفة جدًا';
      case 'invalid-phone-number':
        return 'رقم الجوال غير صحيح';
      case 'invalid-verification-code':
        return 'رمز التحقق غير صحيح';
      case 'session-expired':
        return 'انتهت صلاحية الرمز، الرجاء طلب رمز جديد';
      default:
        return 'حدث خطأ غير متوقع، حاول مرة أخرى';
    }
  }
}

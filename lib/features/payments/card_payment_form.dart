import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:moyasar/moyasar.dart' as moyasar;

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'payment_helpers.dart';
import 'three_d_secure_page.dart';

/// The card form in the app's own style (fields, fonts, and errors under
/// each field), sending the payment through Moyasar's SDK exactly as its
/// own CreditCard widget does: Moyasar.pay with the publishable key, then
/// the bank's 3D Secure page.
///
/// The checks are Moyasar's own (moyasar 3.0.6, CardUtils):
///   - name: English letters, dots and spaces; first and last name;
///   - number: 13-19 digits passing the Luhn check;
///   - expiry: MM/YY, a real month, not in the past;
///   - CVC: 3 or 4 digits.
///
/// [onPaymentResult] receives what the CreditCard widget would send: a
/// moyasar.PaymentResponse, or one of Moyasar's error objects.
class CardPaymentForm extends StatefulWidget {
  const CardPaymentForm({
    super.key,
    required this.config,
    required this.onPaymentResult,
  });

  final moyasar.PaymentConfig config;
  final Future<void> Function(dynamic result) onPaymentResult;

  @override
  State<CardPaymentForm> createState() => _CardPaymentFormState();
}

class _CardPaymentFormState extends State<CardPaymentForm> {
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _expiry = TextEditingController();
  final _cvc = TextEditingController();

  bool _showErrors = false;
  bool _isPaying = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _number, _expiry, _cvc]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _expiry.dispose();
    _cvc.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------
  // Moyasar's checks
  // ---------------------------------------------------------------

  static String _digits(String text) => text.replaceAll(RegExp(r'[^0-9]'), '');

  String? get _nameError {
    final text = _name.text.trim();
    if (text.isEmpty) return 'الاسم على البطاقة مطلوب';
    if (text.split(RegExp(r' +')).length < 2) {
      return 'الاسم الأول والأخير مطلوبان';
    }
    return null;
  }

  String? get _numberError {
    final number = _digits(_number.text);
    if (number.isEmpty) return 'رقم البطاقة مطلوب';
    if (number.length < 13 || number.length > 19 || !_luhn(number)) {
      return 'رقم البطاقة غير صحيح';
    }
    return null;
  }

  String? get _expiryError {
    final digits = _digits(_expiry.text);
    if (digits.isEmpty) return 'تاريخ الانتهاء مطلوب';
    if (digits.length != 4) return 'تاريخ الانتهاء غير صحيح';
    final month = int.parse(digits.substring(0, 2));
    final year = 2000 + int.parse(digits.substring(2));
    if (month < 1 || month > 12) return 'تاريخ الانتهاء غير صحيح';
    // Valid until the end of its month.
    if (!DateTime(year, month + 1).isAfter(DateTime.now())) {
      return 'البطاقة منتهية';
    }
    return null;
  }

  String? get _cvcError {
    final cvc = _digits(_cvc.text);
    if (cvc.isEmpty) return 'رمز التحقق مطلوب';
    if (cvc.length < 3 || cvc.length > 4) return 'رمز التحقق غير صحيح';
    return null;
  }

  static bool _luhn(String number) {
    var sum = 0;
    for (var i = 0; i < number.length; i++) {
      var digit = int.parse(number[number.length - i - 1]);
      if (i.isOdd) digit *= 2;
      sum += digit > 9 ? digit - 9 : digit;
    }
    return sum % 10 == 0;
  }

  /// Shown once the field has something in it, or after pressing pay.
  String? _shown(TextEditingController controller, String? error) =>
      (_showErrors || controller.text.isNotEmpty) ? error : null;

  // ---------------------------------------------------------------
  // Paying
  // ---------------------------------------------------------------

  Future<void> _pay() async {
    setState(() => _showErrors = true);
    if (_nameError != null ||
        _numberError != null ||
        _expiryError != null ||
        _cvcError != null) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isPaying = true);

    final digits = _digits(_expiry.text);
    final source = moyasar.CardPaymentRequestSource(
      creditCardData: moyasar.CardFormModel(
        name: _name.text.trim().replaceAll(RegExp(r' +'), ' '),
        number: _digits(_number.text),
        month: digits.substring(0, 2),
        year: digits.substring(2),
        cvc: _digits(_cvc.text),
      ),
      tokenizeCard: false,
      manualPayment: false,
    );

    dynamic result;
    try {
      result = await moyasar.Moyasar.pay(
        apiKey: widget.config.publishableApiKey,
        paymentRequest: moyasar.PaymentRequest(widget.config, source),
      );
    } catch (e) {
      result = moyasar.ApiError(e.toString());
    }

    // The bank asks for its verification code (3D Secure).
    if (result is moyasar.PaymentResponse &&
        result.status == moyasar.PaymentStatus.initiated &&
        result.source is moyasar.CardPaymentResponseSource) {
      final url =
          (result.source as moyasar.CardPaymentResponseSource).transactionUrl ??
          '';
      if (url.isNotEmpty && mounted) {
        final outcome = await ThreeDSecurePage.open(
          context,
          transactionUrl: url,
        );
        if (outcome != null) {
          if (outcome.status == 'paid') {
            result.status = moyasar.PaymentStatus.paid;
          } else if (outcome.status == 'authorized') {
            result.status = moyasar.PaymentStatus.authorized;
          } else {
            result.status = moyasar.PaymentStatus.failed;
            (result.source as moyasar.CardPaymentResponseSource).message =
                outcome.message;
          }
        }
        // Closed before finishing: stays 'initiated'.
      }
    }

    if (!mounted) return;
    setState(() => _isPaying = false);
    await widget.onPaymentResult(result);
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final amount = PaymentHelpers.formatSar(widget.config.amount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(
          label: 'الاسم على البطاقة',
          controller: _name,
          error: _shown(_name, _nameError),
          hint: 'Name on card',
          keyboard: TextInputType.name,
          formatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z. ]')),
            LengthLimitingTextInputFormatter(60),
          ],
        ),
        _field(
          label: 'رقم البطاقة',
          controller: _number,
          error: _shown(_number, _numberError),
          hint: '0000 0000 0000 0000',
          keyboard: TextInputType.number,
          formatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(19),
            _GroupFormatter(groupSize: 4, separator: ' '),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _field(
                label: 'تاريخ الانتهاء',
                controller: _expiry,
                error: _shown(_expiry, _expiryError),
                hint: 'MM/YY',
                keyboard: TextInputType.number,
                formatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                  _GroupFormatter(groupSize: 2, separator: '/', maxGroups: 2),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _field(
                label: 'رمز التحقق (CVC)',
                controller: _cvc,
                error: _shown(_cvc, _cvcError),
                hint: '123',
                keyboard: TextInputType.number,
                obscure: true,
                formatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ElevatedButton(
          onPressed: _isPaying ? null : _pay,
          child: _isPaying
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text('ادفع $amount ريال'),
        ),
      ],
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String? error,
    required String hint,
    required TextInputType keyboard,
    required List<TextInputFormatter> formatters,
    bool obscure = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTextStyles.labelBold),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: !_isPaying,
            keyboardType: keyboard,
            inputFormatters: formatters,
            obscureText: obscure,
            // Card details read left to right.
            textDirection: TextDirection.ltr,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              hintText: hint,
              hintTextDirection: TextDirection.ltr,
              errorText: error,
              errorMaxLines: 2,
              errorStyle: AppTextStyles.caption.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }
}

/// Inserts [separator] every [groupSize] digits: «4111 1111 …», «09/26».
class _GroupFormatter extends TextInputFormatter {
  _GroupFormatter({
    required this.groupSize,
    required this.separator,
    this.maxGroups,
  });

  final int groupSize;
  final String separator;
  final int? maxGroups;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final groups = i ~/ groupSize;
      if (i > 0 && i % groupSize == 0 && (maxGroups == null || groups < maxGroups!)) {
        buffer.write(separator);
      }
      buffer.write(digits[i]);
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

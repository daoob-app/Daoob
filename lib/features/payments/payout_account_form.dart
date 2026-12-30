import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/validators/iban_validator.dart';
import '../../core/validators/saudi_cities.dart';
import '../../services/wallet_service.dart';
import 'wallet_model.dart';

/// The bank account the Seeker's money is transferred to. Asked for on
/// the first withdrawal (not at sign-up), saved as the default, and
/// opened again from «تعديل».
///
/// Every field is checked live:
///   - IBAN: «SA» fixed beside the field, digits only, at most 22 of
///     them; a checklist (24 characters, a known bank code) ticks as it
///     is typed, and a wrong check number shows under the field;
///   - name: in English, first and last name (Moyasar's own name rule);
///   - city: picked from the list of Saudi cities (saved in English, as a
///     Moyasar payout expects it);
///   - mobile: 05 followed by 8 digits (Moyasar's example: 0555555555).
///
/// Returns the saved [PayoutAccount], or null.
class PayoutAccountForm extends StatefulWidget {
  const PayoutAccountForm({super.key, this.initial, this.mobile = ''});

  final PayoutAccount? initial;

  /// The account's mobile number, to fill the field with.
  final String mobile;

  static Future<PayoutAccount?> show(
    BuildContext context, {
    PayoutAccount? initial,
    String mobile = '',
  }) {
    return showModalBottomSheet<PayoutAccount>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => PayoutAccountForm(initial: initial, mobile: mobile),
    );
  }

  @override
  State<PayoutAccountForm> createState() => _PayoutAccountFormState();
}

class _PayoutAccountFormState extends State<PayoutAccountForm> {
  final WalletService _wallet = WalletService();
  /// The 22 digits after the fixed «SA» box, grouped for reading.
  late final TextEditingController _iban = TextEditingController(
    text: _IbanFormatter.group(
      IbanValidator.digitsAfterSa(widget.initial?.iban ?? ''),
    ),
  );
  late final TextEditingController _name = TextEditingController(
    text: widget.initial?.accountName ?? '',
  );
  late final TextEditingController _mobile = TextEditingController(
    text: widget.initial?.mobile.isNotEmpty == true
        ? widget.initial!.mobile
        : widget.mobile,
  );
  late String _city = SaudiCities.isValid(widget.initial?.city ?? '')
      ? widget.initial!.city
      : '';

  bool _showErrors = false;
  bool _isSaving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    for (final c in [_iban, _name, _mobile]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _iban.dispose();
    _name.dispose();
    _mobile.dispose();
    super.dispose();
  }

  /// The full IBAN: «SA» + the typed digits.
  String get _fullIban => IbanValidator.fromDigits(_iban.text);

  bool get _ibanValid => IbanValidator.validate(_fullIban) == null;

  Future<void> _pickCity() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const _CityPicker(),
    );
    if (picked != null && mounted) setState(() => _city = picked);
  }

  Future<void> _save() async {
    final errors = WalletService.validateAccount(
      iban: _fullIban,
      accountName: _name.text,
      city: _city,
      mobile: _mobile.text,
    );
    setState(() {
      _showErrors = true;
      _saveError = null;
    });
    if (errors.isNotEmpty) return;

    setState(() => _isSaving = true);
    try {
      final account = await _wallet.savePayoutAccount(
        iban: _fullIban,
        accountName: _name.text,
        city: _city,
        mobile: _mobile.text,
      );
      if (!mounted) return;
      Navigator.pop(context, account);
    } on WalletException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nameError = _showErrors || _name.text.trim().isNotEmpty
        ? WalletService.validateAccountName(_name.text)
        : null;
    final mobileError = _showErrors || _mobile.text.length >= 10
        ? WalletService.validateMobile(_mobile.text)
        : null;
    final cityError = _showErrors ? WalletService.validateCity(_city) : null;
    // Shown once all 22 digits are in (a wrong check digit), or on save.
    final ibanComplete =
        IbanValidator.digitsAfterSa(_iban.text).length ==
            IbanValidator.length - 2;
    final ibanError = _showErrors || ibanComplete
        ? IbanValidator.validate(_fullIban)
        : null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 45,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'حسابك البنكي',
                style: AppTextStyles.titleBold,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'يُحفظ كحساب افتراضي للتحويلات القادمة، ويمكنك تعديله في أي وقت.',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),

              // IBAN + live checklist
              Text('رقم الآيبان', style: AppTextStyles.labelBold),
              const SizedBox(height: 6),
              TextField(
                controller: _iban,
                enabled: !_isSaving,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  _IbanFormatter(),
                ],
                decoration: InputDecoration(
                  hintText: '00 0000 0000 0000 0000 0000',
                  errorText: ibanError,
                  prefixIcon: _ibanValid
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.successDark,
                        )
                      : null,
                  // «SA» fixed beside the field, like «+966» on the phone.
                  suffixIcon: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundBlue,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('SA', style: AppTextStyles.labelBold),
                    ),
                  ),
                  suffixIconConstraints: const BoxConstraints(minWidth: 0),
                ),
              ),
              const SizedBox(height: 8),
              _IbanChecklist(iban: _fullIban),
              const SizedBox(height: 16),

              _field(
                label: 'اسم صاحب الحساب كما في البنك (بالإنجليزية)',
                controller: _name,
                error: nameError,
                hint: 'Faisal Alghurayri',
                ltr: true,
                helper: 'الاسم الأول والأخير بالأحرف الإنجليزية',
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z. ]')),
                  LengthLimitingTextInputFormatter(70),
                ],
              ),

              // City: picked from the list
              Text('المدينة', style: AppTextStyles.labelBold),
              const SizedBox(height: 6),
              InkWell(
                onTap: _isSaving ? null : _pickCity,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: InputDecoration(
                    errorText: cityError,
                    suffixIcon: const Icon(Icons.expand_more_rounded),
                  ),
                  child: Text(
                    _city.isEmpty ? 'اختر المدينة' : SaudiCities.arabicOf(_city),
                    style: _city.isEmpty
                        ? AppTextStyles.caption
                        : AppTextStyles.body,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              _field(
                label: 'رقم الجوال',
                controller: _mobile,
                error: mobileError,
                hint: '05XXXXXXXX',
                ltr: true,
                keyboard: TextInputType.phone,
                formatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
              ),

              Text(
                'تُستخدم هذه البيانات للتحويل فقط، ولا يراها إلا أنت وفريق دؤوب.',
                style: AppTextStyles.caption,
              ),
              if (_saveError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _saveError!,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('حفظ الحساب'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _isSaving ? null : () => Navigator.pop(context),
                child: const Text('رجوع'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String? error,
    required String hint,
    bool ltr = false,
    String? helper,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTextStyles.labelBold),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: !_isSaving,
            textDirection: ltr ? TextDirection.ltr : null,
            keyboardType: keyboard,
            inputFormatters: formatters,
            decoration: InputDecoration(
              hintText: hint,
              errorText: error,
              helperText: error == null ? helper : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// The digits after «SA»: digits only (Arabic digits become Latin, a
/// pasted «SA...» IBAN keeps its digits), at most 22, so the IBAN is
/// never more than 24. Grouped like a printed IBAN: «SA53 3040 ...»
/// shows as «53 3040 ...» beside the SA box.
class _IbanFormatter extends TextInputFormatter {
  static const int maxDigits = IbanValidator.length - 2;

  static String group(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 2 || (i > 2 && (i - 2) % 4 == 0)) buffer.write(' ');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var raw = IbanValidator.digitsAfterSa(newValue.text);
    if (raw.length > maxDigits) raw = raw.substring(0, maxDigits);
    final text = group(raw);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// The IBAN rules, each ticked as soon as it passes -- the same card as
/// the password checklist at registration (PasswordStrengthIndicator):
/// peach while something is missing, green once everything passes.
class _IbanChecklist extends StatelessWidget {
  const _IbanChecklist({required this.iban});

  final String iban;

  @override
  Widget build(BuildContext context) {
    final checks = IbanValidator.checks(iban);
    final allPassed = checks.every((c) => c.passed);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: allPassed
            ? AppColors.success.withValues(alpha: 0.20)
            : AppColors.peach.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final check in checks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
              children: [
                Icon(
                  check.passed ? Icons.check_circle : Icons.circle_outlined,
                  size: 14,
                  color: check.passed ? AppColors.success : AppColors.textBrown,
                ),
                const SizedBox(width: 4),
                Text(
                  check.label,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textBrown,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            ),
        ],
      ),
    );
  }
}

/// The list of Saudi cities with a search box.
class _CityPicker extends StatefulWidget {
  const _CityPicker();

  @override
  State<_CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<_CityPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final cities = SaudiCities.sorted
        .where(
          (c) =>
              query.isEmpty ||
              SaudiCities.arabicOf(c).contains(query) ||
              c.toLowerCase().contains(query),
        )
        .toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          children: [
            const SizedBox(height: 16),
            Text('اختر المدينة', style: AppTextStyles.titleBold),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: TextField(
                autofocus: true,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  hintText: 'ابحث عن مدينتك',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: cities.isEmpty
                  ? Center(
                      child: Text(
                        'لا توجد مدينة بهذا الاسم',
                        style: AppTextStyles.bodySmall,
                      ),
                    )
                  : ListView.builder(
                      itemCount: cities.length,
                      itemBuilder: (context, index) => ListTile(
                        title: Text(
                          SaudiCities.arabicOf(cities[index]),
                          style: AppTextStyles.body,
                        ),
                        trailing: Text(
                          cities[index],
                          style: AppTextStyles.caption,
                        ),
                        onTap: () => Navigator.pop(context, cities[index]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

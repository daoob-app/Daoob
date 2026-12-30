import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/validators/field_validators.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';
import 'seeker_edit_account_controller.dart';

/// What the availability page hands back to the edit screen.
class SeekerAvailability {
  const SeekerAvailability({
    required this.days,
    required this.timePeriod,
    required this.weeklyHours,
  });

  final Set<String> days;
  final String? timePeriod;
  final int weeklyHours;
}

/// Seeker edit -- days, preferred period and weekly hours on their own
/// page. Pops with a [SeekerAvailability] once everything is valid;
/// going back changes nothing.
class SeekerAvailabilityView extends StatefulWidget {
  const SeekerAvailabilityView({super.key, required this.initial});

  final SeekerAvailability initial;

  @override
  State<SeekerAvailabilityView> createState() => _SeekerAvailabilityViewState();
}

class _SeekerAvailabilityViewState extends State<SeekerAvailabilityView> {
  late final Set<String> _days = {...widget.initial.days};
  late String? _period = widget.initial.timePeriod;
  late final TextEditingController _hoursController = TextEditingController(
    text: '${widget.initial.weeklyHours}',
  );

  String? _daysError;
  String? _periodError;
  String? _hoursError;

  int get _hours => int.tryParse(_hoursController.text.trim()) ?? 0;

  @override
  void dispose() {
    _hoursController.dispose();
    super.dispose();
  }

  void _setHours(int value) {
    final clamped = value.clamp(1, FieldValidators.maxWeeklyHours).toInt();
    setState(() {
      _hoursController.text = '$clamped';
      _hoursError = null;
    });
  }

  void _confirm() {
    setState(() {
      _daysError = FieldValidators.validateAvailableDays(_days);
      _periodError = FieldValidators.validateTimePeriod(_period);
      _hoursError = FieldValidators.validateWeeklyHours(_hoursController.text);
    });
    if (_daysError != null || _periodError != null || _hoursError != null) {
      return;
    }

    Navigator.pop(
      context,
      SeekerAvailability(
        days: _days,
        timePeriod: _period,
        weeklyHours: _hours,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F9FF),
        appBar: const HoneycombAppBar(title: 'التوفر'),
        bottomNavigationBar: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _confirm,
                child: const Text('تأكيد'),
              ),
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _card(
                title: 'الأيام المتاحة',
                error: _daysError,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SeekerEditAccountController.weekDays.map((day) {
                    final selected = _days.contains(day);
                    return _choice(
                      selected: selected,
                      hasError: _daysError != null,
                      onTap: () => setState(() {
                        if (!_days.remove(day)) _days.add(day);
                        _daysError = null;
                      }),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (selected) ...[
                            const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: AppColors.successDark,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(day, style: _labelStyle(selected)),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
              _card(
                title: 'الفترة المفضلة',
                error: _periodError,
                child: Row(
                  children: [
                    for (final period
                        in SeekerEditAccountController.timePeriods) ...[
                      if (period != SeekerEditAccountController.timePeriods.first)
                        const SizedBox(width: 8),
                      Expanded(
                        child: _choice(
                          selected: _period == period,
                          hasError: _periodError != null,
                          // Tapping the chosen one clears it, like
                          // registration.
                          onTap: () => setState(() {
                            _period = _period == period ? null : period;
                            _periodError = null;
                          }),
                          child: Column(
                            children: [
                              Text(
                                period,
                                style: _labelStyle(_period == period),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                SeekerEditAccountController
                                        .timePeriodHours[period] ??
                                    '',
                                style: AppTextStyles.caption.copyWith(
                                  color: _period == period
                                      ? AppColors.successDark
                                      : AppColors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              _card(
                title: 'الساعات الأسبوعية',
                error: _hoursError,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _roundButton(
                          icon: Icons.add_rounded,
                          onPressed: _hours < FieldValidators.maxWeeklyHours
                              ? () => _setHours(_hours + 1)
                              : null,
                        ),
                        const SizedBox(width: 20),
                        SizedBox(
                          width: 86,
                          child: TextField(
                            controller: _hoursController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              _ArabicDigitsFormatter(),
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(2),
                            ],
                            textAlign: TextAlign.center,
                            style: AppTextStyles.heading.copyWith(
                              fontSize: 36,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: false,
                              contentPadding: const EdgeInsets.only(bottom: 4),
                              enabledBorder: UnderlineInputBorder(
                                borderSide: BorderSide(
                                  color: _hoursError != null
                                      ? AppColors.error
                                      : AppColors.primaryBlue,
                                  width: 3,
                                ),
                              ),
                              focusedBorder: UnderlineInputBorder(
                                borderSide: BorderSide(
                                  color: _hoursError != null
                                      ? AppColors.error
                                      : AppColors.primaryBlue,
                                  width: 3,
                                ),
                              ),
                            ),
                            onChanged: (_) =>
                                setState(() => _hoursError = null),
                          ),
                        ),
                        const SizedBox(width: 20),
                        _roundButton(
                          icon: Icons.remove_rounded,
                          onPressed: _hours > 1
                              ? () => _setHours(_hours - 1)
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'ساعة أسبوعيًا',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.grey,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'الحد الأقصى ${FieldValidators.maxWeeklyHours} ساعة',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _labelStyle(bool selected) => AppTextStyles.body.copyWith(
    color: selected ? AppColors.successDark : AppColors.textBrown,
    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
  );

  /// A grey tile that turns green with a green border when chosen -- the
  /// same green as the chips on the skills and field pages.
  Widget _choice({
    required bool selected,
    required bool hasError,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Material(
      color: selected ? AppColors.successLight : const Color(0xFFF1F3F6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected
              ? AppColors.success
              : (hasError ? AppColors.error : Colors.transparent),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: child,
        ),
      ),
    );
  }

  /// The round light-blue − / + buttons.
  Widget _roundButton({required IconData icon, VoidCallback? onPressed}) {
    return IconButton.filled(
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.backgroundBlue,
        foregroundColor: AppColors.primaryBlue,
        disabledBackgroundColor: AppColors.lightGrey,
        disabledForegroundColor: AppColors.grey,
        fixedSize: const Size(48, 48),
      ),
      icon: Icon(icon),
    );
  }

  /// White card with the honey bar and a title, like the edit screen.
  Widget _card({
    required String title,
    required Widget child,
    String? error,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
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
          child,
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                error,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Turns Arabic-Indic digits (٠١٢...) into 0-9, same as registration.
class _ArabicDigitsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    var text = newValue.text;
    for (var i = 0; i < 10; i++) {
      text = text.replaceAll(arabic[i], '$i');
    }
    return newValue.copyWith(text: text);
  }
}

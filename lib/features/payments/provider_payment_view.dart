import 'package:flutter/material.dart';
import 'package:moyasar/moyasar.dart' as moyasar;

import '../../core/config/moyasar_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/honeycomb_app_bar.dart';
import '../../services/applicant_review_service.dart';
import '../../services/payment_service.dart';
import '../provider/models/opportunity_applicant_model.dart';
import '../provider/models/provider_opportunity_model.dart';
import 'card_payment_form.dart';
import 'payment_helpers.dart';
import 'payment_model.dart';

/// Provider -- pays the opportunity's amount, then accepts the applicant
/// (#67).
///
/// The order never changes: startPayment (the record exists before the
/// card form) -> Moyasar's card form -> confirmPayment (asked to Moyasar
/// itself) -> acceptApplicant. Nobody is accepted unless the payment is
/// confirmed, and a confirmed payment is never charged twice:
///   - the record's id is the application id, and its givenId is the
///     Moyasar payment id, so a retry of the same attempt is idempotent;
///   - an earlier attempt (the app closed during 3D Secure, a network
///     error) is asked about first (PaymentService.prepareCheckout);
///   - paid but the acceptance failed: the screen offers to finish it;
///     if it can't be finished any more, the money goes back at once.
///
/// Pops `true` once the applicant is accepted.
class ProviderPaymentView extends StatefulWidget {
  const ProviderPaymentView({
    super.key,
    required this.opportunity,
    required this.applicant,
  });

  final ProviderOpportunityModel opportunity;
  final OpportunityApplicantModel applicant;

  static Future<bool> open(
    BuildContext context, {
    required ProviderOpportunityModel opportunity,
    required OpportunityApplicantModel applicant,
  }) async {
    final accepted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProviderPaymentView(
          opportunity: opportunity,
          applicant: applicant,
        ),
      ),
    );
    return accepted == true;
  }

  @override
  State<ProviderPaymentView> createState() => _ProviderPaymentViewState();
}

enum _Phase { preparing, form, verifying, accepting, acceptFailed, blocked }

class _ProviderPaymentViewState extends State<ProviderPaymentView> {
  final PaymentService _payments = PaymentService();
  final ApplicantReviewService _review = ApplicantReviewService();

  _Phase _phase = _Phase.preparing;
  PaymentModel? _payment;

  /// Shown above the card form (the last attempt's failure) or on the
  /// blocked / acceptFailed states.
  String? _message;

  /// Why the acceptance can't happen at all (nothing charged, or the
  /// money already went back).
  String? _blockedTitle;

  String get _applicationId => widget.applicant.applicationId;

  bool get _busy =>
      _phase == _Phase.preparing ||
      _phase == _Phase.verifying ||
      _phase == _Phase.accepting;

  /// These mean the application can't be accepted any more, whatever is
  /// retried.
  static const Set<String> _finalAcceptErrors = {
    ApplicantMessages.alreadyFilled,
    ApplicantMessages.alreadyDecided,
    ApplicantMessages.applicationCancelled,
    ApplicantMessages.applicationGone,
    ApplicantMessages.opportunityGone,
    ApplicantMessages.deadlinePassed,
    ApplicantMessages.wrongOpportunity,
    ApplicantMessages.notYourOpportunity,
  };

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  // ---------------------------------------------------------------
  // Steps
  // ---------------------------------------------------------------

  /// Checks the application can still be accepted (before any charge),
  /// then gets the payment record ready.
  Future<void> _prepare({String? message}) async {
    setState(() {
      _phase = _Phase.preparing;
      _message = message;
    });

    try {
      await _review.checkCanAccept(
        applicationId: _applicationId,
        opportunityId: widget.opportunity.id,
      );
    } on ApplicantReviewException catch (e) {
      if (!mounted) return;
      // A payment already held for it can't be used: give it back.
      final refunded = await _refundIfHeld();
      if (!mounted) return;
      setState(() {
        _phase = _Phase.blocked;
        _blockedTitle = 'لا يمكن قبول هذا المتقدم';
        _message = refunded
            ? '${e.message}\nأُعيد المبلغ المدفوع إلى بطاقتك.'
            : e.message;
      });
      return;
    }

    try {
      final payment = await _payments.prepareCheckout(
        opportunityId: widget.opportunity.id,
        applicationId: _applicationId,
        payeeId: widget.applicant.seekerId,
        amountSar: widget.opportunity.paymentAmount,
      );
      if (!mounted) return;
      _payment = payment;
      if (payment.status == PaymentStatus.paid) {
        await _accept();
        return;
      }
      setState(() => _phase = _Phase.form);
    } on PaymentException catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.blocked;
        _blockedTitle = 'تعذر تجهيز الدفع';
        _message = e.message;
      });
    }
  }

  /// Everything Moyasar's card form can hand back.
  Future<void> _onPaymentResult(dynamic result) async {
    if (!mounted) return;

    if (result is moyasar.PaymentResponse) {
      switch (result.status) {
        case moyasar.PaymentStatus.paid:
          await _verify(result.id);
          return;
        case moyasar.PaymentStatus.failed:
          // Asking Moyasar records the failure and gives the reason.
          await _verify(result.id);
          return;
        default:
          // 3D Secure not finished. The next attempt asks Moyasar about
          // this one first, so it can't be charged twice.
          await _prepare(message: PaymentMessages.authenticationFailed);
          return;
      }
    }

    if (result is moyasar.PaymentCanceledError) {
      // Nothing was sent: the same attempt stays ready.
      setState(() => _message = PaymentMessages.paymentCanceled);
      return;
    }

    if (result is moyasar.NetworkError || result is moyasar.TimeoutError) {
      // The payment may have gone through: ask before anything else.
      setState(() => _phase = _Phase.verifying);
      try {
        final paid = await _payments.reconcileUnknownResult(_applicationId);
        if (!mounted) return;
        if (paid != null && paid.status == PaymentStatus.paid) {
          _payment = paid;
          await _accept();
          return;
        }
        setState(() {
          _phase = _Phase.form;
          _message = PaymentMessages.noConnection;
        });
      } on PaymentException catch (e) {
        if (!mounted) return;
        await _prepare(message: e.message);
      }
      return;
    }

    // Validation, authentication, API or unknown errors: this attempt
    // is over. Recorded as failed, and a new one is prepared.
    final message = result is moyasar.AuthError
        ? PaymentMessages.paymentSettingsMissing
        : PaymentHelpers.messageForSdkError(result as Object);
    try {
      await _payments.markFailed(
        applicationId: _applicationId,
        reason: _sdkErrorText(result),
      );
    } catch (_) {
      // The next prepare asks Moyasar about this attempt anyway.
    }
    if (!mounted) return;
    await _prepare(message: message);
  }

  /// Asks Moyasar for the payment itself; only a confirmed 'paid' with
  /// the right amount goes on to the acceptance.
  Future<void> _verify(String moyasarPaymentId) async {
    setState(() => _phase = _Phase.verifying);
    try {
      final payment = await _payments.confirmPayment(
        applicationId: _applicationId,
        moyasarPaymentId: moyasarPaymentId,
      );
      if (!mounted) return;
      _payment = payment;
      await _accept();
    } on PaymentException catch (e) {
      if (!mounted) return;
      // Declined, or 3D Secure failed: a new attempt with the reason.
      await _prepare(message: e.message);
    }
  }

  Future<void> _accept() async {
    setState(() {
      _phase = _Phase.accepting;
      _message = null;
    });
    try {
      await _review.acceptApplicant(
        applicationId: _applicationId,
        opportunityId: widget.opportunity.id,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApplicantReviewException catch (e) {
      if (!mounted) return;
      if (_finalAcceptErrors.contains(e.message)) {
        final refunded = await _refundIfHeld();
        if (!mounted) return;
        setState(() {
          _phase = _Phase.blocked;
          _blockedTitle = 'لم يكتمل القبول';
          _message = refunded
              ? '${e.message}\nأُعيد المبلغ إلى بطاقتك، ولم يُقبل أي متقدم.'
              : '${e.message}\nسيُعاد المبلغ إلى بطاقتك تلقائيًا خلال ساعة.';
        });
        return;
      }
      // Paid, and the acceptance can still be finished (e.g. offline).
      setState(() {
        _phase = _Phase.acceptFailed;
        _message = e.message;
      });
    }
  }

  /// Gives back a payment that can no longer become an acceptance.
  /// True if the money went back now.
  Future<bool> _refundIfHeld() async {
    try {
      final payment = await _payments.getPayment(_applicationId);
      if (payment == null || payment.status != PaymentStatus.paid) {
        return false;
      }
      await _payments.refundPayment(
        applicationId: _applicationId,
        reason: PaymentService.refundReasonNotAccepted,
      );
      return true;
    } catch (_) {
      // PaymentService.settleOrphanPayments retries when the
      // opportunities list loads.
      return false;
    }
  }

  static String _sdkErrorText(dynamic error) {
    try {
      final message = (error as dynamic).message;
      if (message is String && message.isNotEmpty) return message;
    } catch (_) {}
    return error.runtimeType.toString();
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Leaving while Moyasar or Firestore is answering would hide the
      // result; the record makes it safe, but the screen waits anyway.
      canPop: !_busy,
      child: Scaffold(
        // Same as the rounded edge of the app bar (no white band).
        backgroundColor: const Color(0xFFF5F9FF),
        appBar: HoneycombAppBar(
          title: 'الدفع وقبول المتقدم',
          onBack: _busy ? () {} : () => Navigator.pop(context, false),
        ),
        body: SafeArea(child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    switch (_phase) {
      case _Phase.preparing:
        return _progress('جارٍ تجهيز الدفع…');
      case _Phase.verifying:
        return _progress('جارٍ التحقق من الدفع مع البنك…');
      case _Phase.accepting:
        return _progress('تم الدفع، جارٍ إتمام القبول…');
      case _Phase.blocked:
        return _blocked();
      case _Phase.acceptFailed:
        return _acceptFailed();
      case _Phase.form:
        return _form();
    }
  }

  Widget _progress(String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 18),
            Text(text, style: AppTextStyles.body, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'لا تغلق التطبيق حتى تكتمل العملية.',
              style: AppTextStyles.caption,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _form() {
    final payment = _payment!;
    final config = moyasar.PaymentConfig(
      publishableApiKey: MoyasarConfig.publishableKey,
      amount: payment.amount,
      currency: MoyasarConfig.currency,
      description: 'دؤوب: ${widget.opportunity.title}',
      givenID: payment.givenId,
      metadata: {
        'applicationId': _applicationId,
        'opportunityId': widget.opportunity.id,
      },
      creditCard: moyasar.CreditCardConfig(saveCard: false, manual: false),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _summaryCard(payment),
          const SizedBox(height: 14),
          if (_message != null) ...[
            _errorBox(_message!),
            const SizedBox(height: 14),
          ],
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('بيانات البطاقة', style: AppTextStyles.subheadingBold),
                const SizedBox(height: 14),
                CardPaymentForm(
                  // A new attempt (new givenId) gets a fresh form.
                  key: ValueKey(payment.givenId),
                  config: config,
                  onPaymentResult: _onPaymentResult,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(PaymentModel payment) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${PaymentHelpers.formatSar(payment.amount)} ريال',
            style: AppTextStyles.heading.copyWith(color: AppColors.textBrown),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'قيمة «${widget.opportunity.title}»',
            style: AppTextStyles.bodySmall,
            textAlign: TextAlign.center,
          ),
          const Divider(height: 28, color: AppColors.lightGrey),
          _row(Icons.person_outline, 'المتقدم', widget.applicant.fullName),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 19, color: AppColors.primaryBlue),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
          ),
        ),
        Flexible(
          child: Text(
            value,
            style: AppTextStyles.labelBold,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _errorBox(String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: AppColors.error, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blocked() {
    return _stateView(
      icon: Icons.block_rounded,
      iconColor: AppColors.error,
      title: _blockedTitle ?? 'تعذر الدفع',
      message: _message ?? '',
      primaryLabel: 'رجوع',
      onPrimary: () => Navigator.pop(context, false),
    );
  }

  Widget _acceptFailed() {
    return _stateView(
      icon: Icons.verified_user_outlined,
      iconColor: AppColors.successDark,
      title: 'تم الدفع ولم يكتمل القبول',
      message:
          '${_message ?? ''}\nالمبلغ محفوظ ولن يُخصم مرة ثانية. أكمل القبول '
          'الآن، وإن لم يكتمل خلال ساعة يُعاد المبلغ إلى بطاقتك تلقائيًا.',
      primaryLabel: 'إكمال القبول',
      onPrimary: _accept,
      secondaryLabel: 'لاحقًا',
      onSecondary: () => Navigator.pop(context, false),
    );
  }

  Widget _stateView({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String message,
    required String primaryLabel,
    required VoidCallback onPrimary,
    String? secondaryLabel,
    VoidCallback? onSecondary,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: iconColor),
            const SizedBox(height: 16),
            Text(
              title,
              style: AppTextStyles.subheadingBold,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: AppTextStyles.body,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onPrimary,
                child: Text(primaryLabel),
              ),
            ),
            if (secondaryLabel != null) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onSecondary,
                  child: Text(secondaryLabel),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

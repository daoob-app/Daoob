import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_message_dialog.dart';
import '../../core/widgets/honeycomb_app_bar.dart';
import '../../core/widgets/state_message_view.dart';
import '../../core/widgets/tip_box.dart';
import '../../services/wallet_service.dart';
import 'payment_helpers.dart';
import 'payout_account_form.dart';
import 'wallet_model.dart';

/// Seeker -- «المحفظة»: the balance from approved work, the history, and
/// «تحويل الرصيد إلى حسابي».
///
/// The wallet is numbers, not money (gateways only collect). A transfer
/// takes the amount out of the balance at once, and the Seeker is told
/// it arrives within [WalletService.transferWorkingDays] working days.
class SeekerWalletView extends StatefulWidget {
  const SeekerWalletView({super.key});

  @override
  State<SeekerWalletView> createState() => _SeekerWalletViewState();
}

class _SeekerWalletViewState extends State<SeekerWalletView> {
  final WalletService _service = WalletService();
  late final Stream<WalletModel> _wallet = _service.watchMyWallet();
  late final Stream<List<WalletTransaction>> _history = _service
      .watchMyTransactions();

  bool _isWorking = false;

  Future<void> _withdraw(WalletModel wallet) async {
    final problem = WalletService.withdrawalProblem(wallet, wallet.balance);
    if (problem != null) {
      await AppMessageDialog.error(
        context,
        title: 'لا يمكن التحويل الآن',
        message: problem,
      );
      return;
    }

    setState(() => _isWorking = true);
    PayoutAccount? account;
    try {
      account = await _service.getPayoutAccount();
      if (account == null) {
        final mobile = await _service.getAccountMobile();
        if (!mounted) return;
        setState(() => _isWorking = false);
        account = await PayoutAccountForm.show(context, mobile: mobile);
        if (account == null || !mounted) return;
      }
    } on WalletException catch (e) {
      if (!mounted) return;
      setState(() => _isWorking = false);
      await AppMessageDialog.error(
        context,
        title: 'تعذر تحميل حسابك البنكي',
        message: e.message,
      );
      return;
    }
    if (!mounted) return;
    setState(() => _isWorking = false);
    final chosen = account;

    final confirmed = await _WithdrawSheet.show(
      context,
      wallet: wallet,
      account: chosen,
      onEditAccount: () async {
        final mobile = await _service.getAccountMobile();
        if (!mounted) return null;
        return PayoutAccountForm.show(
          context,
          initial: chosen,
          mobile: mobile,
        );
      },
    );
    if (confirmed == null || !mounted) return;

    setState(() => _isWorking = true);
    try {
      final expectedBy = await _service.requestWithdrawal(amount: confirmed);
      if (!mounted) return;
      setState(() => _isWorking = false);
      // The app's own success message, like every other one. A little
      // longer than usual so the expected date can be read; a tap hides it.
      await AppMessageDialog.success(
        context,
        title: WalletMessages.transferSentTitle,
        message: WalletMessages.transferSentBody(expectedBy),
        autoClose: const Duration(seconds: 5),
      );
    } on WalletException catch (e) {
      if (!mounted) return;
      setState(() => _isWorking = false);
      await AppMessageDialog.error(
        context,
        title: 'تعذر إرسال طلب التحويل',
        message: e.message,
      );
    }
  }

  Future<void> _editAccount() async {
    setState(() => _isWorking = true);
    try {
      final account = await _service.getPayoutAccount();
      final mobile = await _service.getAccountMobile();
      if (!mounted) return;
      setState(() => _isWorking = false);
      final saved = await PayoutAccountForm.show(
        context,
        initial: account,
        mobile: mobile,
      );
      if (saved != null && mounted) {
        AppMessageDialog.success(context, title: WalletMessages.accountSaved);
      }
    } on WalletException catch (e) {
      if (!mounted) return;
      setState(() => _isWorking = false);
      await AppMessageDialog.error(
        context,
        title: 'تعذر تحميل حسابك البنكي',
        message: e.message,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Same as the rounded edge of the app bar (no white band).
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: const HoneycombAppBar(title: 'المحفظة'),
      body: StreamBuilder<WalletModel>(
        stream: _wallet,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return StateMessageView(
              imageAsset: 'assets/images/character/bee_hands_on_hips.png',
              title: 'تعذر تحميل المحفظة',
              message: 'تحقق من اتصالك بالإنترنت ثم حاول مرة أخرى.',
              onRetry: () => setState(() {}),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final wallet = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              _balanceCard(wallet),
              const SizedBox(height: 14),
              TextButton.icon(
                onPressed: _isWorking ? null : _editAccount,
                icon: const Icon(Icons.account_balance_outlined),
                label: const Text('الحساب البنكي للتحويل'),
              ),
              const SizedBox(height: 6),
              Text('سجل المحفظة', style: AppTextStyles.subheadingBold),
              const SizedBox(height: 10),
              _historyList(),
            ],
          );
        },
      ),
    );
  }

  Widget _balanceCard(WalletModel wallet) {
    final problem = WalletService.withdrawalProblem(wallet, wallet.balance);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryBlue, Color(0xFF8CCBFF)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'الرصيد المتاح',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.white),
          ),
          const SizedBox(height: 6),
          Text(
            '${PaymentHelpers.formatSar(wallet.balance)} ريال',
            style: AppTextStyles.heading.copyWith(
              color: AppColors.white,
              fontSize: 34,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _isWorking || problem != null
                ? null
                : () => _withdraw(wallet),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.white,
              foregroundColor: AppColors.primaryBlue,
              disabledBackgroundColor: AppColors.white.withValues(alpha: 0.5),
            ),
            icon: _isWorking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.account_balance_rounded),
            label: const Text('تحويل الرصيد إلى حسابي البنكي'),
          ),
          if (problem != null) ...[
            const SizedBox(height: 8),
            Text(
              problem,
              style: AppTextStyles.caption.copyWith(color: AppColors.white),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  Widget _historyList() {
    return StreamBuilder<List<WalletTransaction>>(
      stream: _history,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('تعذر تحميل السجل.', style: AppTextStyles.bodySmall);
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const TipBox(
            'لا توجد عمليات بعد. عند اعتماد عملك يُضاف المبلغ هنا.',
            icon: Icons.account_balance_wallet_outlined,
          );
        }
        return Column(
          children: [for (final item in items) _historyTile(item)],
        );
      },
    );
  }

  Widget _historyTile(WalletTransaction item) {
    final String title;
    final String subtitle;
    final IconData icon;
    final Color color;
    String sign = '';

    if (item.isCredit) {
      title = 'إيداع من فرصة';
      subtitle = 'اعتُمد العمل';
      icon = Icons.south_west_rounded;
      color = AppColors.successDark;
      sign = '+';
    } else {
      final expected = item.expectedBy;
      title = 'تحويل إلى حسابك البنكي';
      subtitle = expected == null
          ? 'يصل خلال ${WalletService.transferWorkingDays} أيام عمل'
          : 'يصل بحلول ${WalletService.formatDay(expected)}';
      icon = Icons.north_east_rounded;
      color = AppColors.primaryBlue;
      sign = '-';
    }

    final date = item.createdAt;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.labelBold),
                const SizedBox(height: 2),
                Text(
                  [
                    subtitle,
                    if (date != null) '${date.day}/${date.month}/${date.year}',
                  ].join(' · '),
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          Text(
            '$sign${PaymentHelpers.formatSar(item.amount)} ريال',
            style: AppTextStyles.labelBold.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// Confirms the transfer: the amount (all of it by default) and the
/// account it goes to, with «تعديل». Returns the amount in halalas.
class _WithdrawSheet extends StatefulWidget {
  const _WithdrawSheet({
    required this.wallet,
    required this.account,
    required this.onEditAccount,
  });

  final WalletModel wallet;
  final PayoutAccount account;
  final Future<PayoutAccount?> Function() onEditAccount;

  static Future<int?> show(
    BuildContext context, {
    required WalletModel wallet,
    required PayoutAccount account,
    required Future<PayoutAccount?> Function() onEditAccount,
  }) {
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _WithdrawSheet(
        wallet: wallet,
        account: account,
        onEditAccount: onEditAccount,
      ),
    );
  }

  @override
  State<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<_WithdrawSheet> {
  late PayoutAccount _account = widget.account;
  late final TextEditingController _amount = TextEditingController(
    text: PaymentHelpers.formatSar(widget.wallet.balance),
  );
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  int? get _halalas {
    final value = double.tryParse(_amount.text.trim());
    return value == null ? null : PaymentHelpers.toHalalas(value);
  }

  void _confirm() {
    final amount = _halalas;
    if (amount == null) {
      setState(() => _error = WalletMessages.amountInvalid);
      return;
    }
    final problem = WalletService.withdrawalProblem(widget.wallet, amount);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.pop(context, amount);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تحويل الرصيد',
                style: AppTextStyles.titleBold,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text('المبلغ (ريال)', style: AppTextStyles.labelBold),
              const SizedBox(height: 6),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: InputDecoration(
                  errorText: _error,
                  helperText:
                      'المتاح ${PaymentHelpers.formatSar(widget.wallet.balance)} ريال · '
                      'الحد الأدنى ${PaymentHelpers.formatSar(WalletService.minimumWithdrawal)} ريال',
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.backgroundBlue,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.account_balance_outlined,
                      color: AppColors.primaryBlue,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_account.bankName, style: AppTextStyles.labelBold),
                          Text(
                            _account.ibanGrouped,
                            textDirection: TextDirection.ltr,
                            style: AppTextStyles.caption,
                          ),
                          Text(_account.accountName, style: AppTextStyles.caption),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final edited = await widget.onEditAccount();
                        if (edited != null && mounted) {
                          setState(() => _account = edited);
                        }
                      },
                      child: const Text('تعديل'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'تصلك الحوالة خلال ${WalletService.transferWorkingDays} أيام عمل '
                '(من الأحد إلى الخميس).',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _confirm,
                child: const Text('تأكيد طلب التحويل'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('رجوع'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

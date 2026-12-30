import 'package:flutter/material.dart';
import 'package:moyasar/moyasar.dart' as moyasar;
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// What the bank's 3D Secure page answered: Moyasar redirects to the
/// payment's callback URL with `?status=paid|failed&message=...`.
class ThreeDSecureOutcome {
  const ThreeDSecureOutcome({required this.status, required this.message});

  final String status;
  final String message;
}

/// The bank's verification page (3D Secure), in the app's own frame.
///
/// Pops a [ThreeDSecureOutcome] once Moyasar redirects to the callback
/// URL, or null if the Provider closed it before finishing (the payment
/// then stays 'initiated', and the next attempt asks Moyasar about it
/// first, so it is never charged twice).
class ThreeDSecurePage extends StatefulWidget {
  const ThreeDSecurePage({super.key, required this.transactionUrl});

  final String transactionUrl;

  static Future<ThreeDSecureOutcome?> open(
    BuildContext context, {
    required String transactionUrl,
  }) {
    return Navigator.push<ThreeDSecureOutcome>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ThreeDSecurePage(transactionUrl: transactionUrl),
      ),
    );
  }

  @override
  State<ThreeDSecurePage> createState() => _ThreeDSecurePageState();
}

class _ThreeDSecurePageState extends State<ThreeDSecurePage> {
  late final WebViewController _controller;
  final Uri _callback = Uri.parse(moyasar.PaymentConfig.callbackUrl);
  bool _isLoading = true;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (_isCallback(request.url)) {
              _finish(request.url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageStarted: (url) {
            if (_isCallback(url)) _finish(url);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.transactionUrl));
  }

  bool _isCallback(String url) => Uri.tryParse(url)?.host == _callback.host;

  void _finish(String url) {
    if (_finished || !mounted) return;
    _finished = true;
    final query = Uri.parse(url).queryParameters;
    Navigator.pop(
      context,
      ThreeDSecureOutcome(
        status: query['status'] ?? '',
        message: query['message'] ?? '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.white,
        elevation: 0,
        title: Text('التحقق من البنك', style: AppTextStyles.subheadingBold),
        actions: [
          IconButton(
            tooltip: 'إغلاق',
            icon: const Icon(Icons.close_rounded, color: AppColors.textBrown),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

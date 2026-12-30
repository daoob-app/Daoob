import 'package:flutter/material.dart';

import 'agreement_view.dart';

class ServiceAgreementView extends StatelessWidget {
    const ServiceAgreementView({super.key, this.notice});

  /// e.g. on the opportunity page: read it, then come back and agree.
  final String? notice;

  @override
  Widget build(BuildContext context) {
    return AgreementView(
      docId: 'service_agreement',
      fallbackTitle: 'اتفاقية الخدمة',
      notice: notice,
    );
  }
}
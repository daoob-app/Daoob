import 'package:flutter/material.dart';

import 'agreement_view.dart';

class UserAgreementView extends StatelessWidget {
  const UserAgreementView({super.key});

  @override
  Widget build(BuildContext context) {
    return const AgreementView(
      docId: 'user_agreement',
      fallbackTitle: 'اتفاقية استخدام دؤوب',
    );
  }
}
import '../../../services/auth_service.dart';
import '../../../services/opportunity_service.dart';
import '../models/provider_opportunity_model.dart';

class ProviderPublishOpportunityController {
  final AuthService _authService = AuthService();

  final OpportunityService _opportunityService = OpportunityService();

  bool agreedToServiceAgreement = false;

  Future<void> publish(ProviderOpportunityModel opportunity) async {
    final uid = _authService.currentUser?.uid;

    if (uid == null) {
      throw Exception('انتهت جلسة تسجيل الدخول، الرجاء تسجيل الدخول مرة أخرى');
    }

    if (!agreedToServiceAgreement) {
      throw Exception('يجب الموافقة على اتفاقية الخدمة');
    }

    final publishedOpportunity = ProviderOpportunityModel(
      id: '',
      providerId: uid,
      title: opportunity.title,
      description: opportunity.description,
      requiredSkills: opportunity.requiredSkills,
      paymentAmount: opportunity.paymentAmount,
      postingDate: DateTime.now(),
      deadline: opportunity.deadline,
      status: 'published',
      serviceAgreementAccepted: true,
      acceptedSeekerId: null,
      maxRevisions: opportunity.maxRevisions,
      allowPortfolio: opportunity.allowPortfolio,
    );

    await _opportunityService.publishOpportunity(publishedOpportunity);
  }
}

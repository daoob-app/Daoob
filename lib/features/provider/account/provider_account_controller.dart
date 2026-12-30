import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../services/auth_service.dart';
import '../../../services/provider_service.dart';
import '../models/provider_model.dart';
import '../../../services/expertise_field_service.dart';


/// Controller for the Provider's own Account page (private "My Account"
/// view -- not the public-facing profile others see).
class ProviderAccountController {
  final AuthService _authService = AuthService();
  final ProviderService _providerService = ProviderService();
final ExpertiseFieldService _expertiseFieldService = ExpertiseFieldService();

  /// The six avatar options a Provider can choose from.
  static const List<String> avatarOptions = [
    'assets/images/character/icon_provider_1.png',
    'assets/images/character/icon_provider_2.png',
    'assets/images/character/icon_provider_3.png',
    'assets/images/character/icon_provider_4.png',
    'assets/images/character/icon_provider_5.png',
    'assets/images/character/icon_provider_6.png',
  ];

  static const List<String> companyAvatarOptions = [
    'assets/images/character/icon_company_1.png',
    'assets/images/character/icon_company_2.png',
    'assets/images/character/icon_company_3.png',
    'assets/images/character/icon_company_4.png',
    'assets/images/character/icon_company_5.png',
    'assets/images/character/icon_company_6.png',
  ];

  /// Loads the currently signed-in Provider's data from Firestore.
  Future<ProviderModel?> loadProvider() async {
    final uid = _authService.currentUser?.uid;
    if (uid == null) return null;
    return _providerService.getProvider(uid);
  }
    /// Expertise is stored as field ids, so the Arabic names are looked
  /// up for display. A lookup failure isn't fatal: the ids are returned
  /// instead, so the account page still renders.
  Future<List<String>> loadFieldNames(List<String> ids) async {
    if (ids.isEmpty) return [];
    try {
      return await _expertiseFieldService.namesForIds(ids);
    } catch (_) {
      return ids;
    }
  }
  /// How many of this Provider's opportunities are completed (the work
  /// was approved). Counted on the server, so no documents are
  /// downloaded. A failure shows 0 instead of breaking the page.
  Future<int> loadCompletedOpportunitiesCount() async {
    final uid = _authService.currentUser?.uid;
    if (uid == null) return 0;
    try {
      final result = await FirebaseFirestore.instance
          .collection('opportunities')
          .where('providerId', isEqualTo: uid)
          .where('status', isEqualTo: 'completed')
          .count()
          .get();
      return result.count ?? 0;
    } catch (_) {
      return 0;
    }
  }
  /// Saves a newly chosen avatar, both to Firestore and returns the
  /// updated model so the caller can refresh its UI immediately.
  Future<ProviderModel> updateAvatar(
    ProviderModel provider,
    String avatarAsset,
  ) async {
    final updated = ProviderModel(
      uid: provider.uid,
      firstName: provider.firstName,
      lastName: provider.lastName,
      email: provider.email,
      phone: provider.phone,
      dateOfBirth: provider.dateOfBirth,
      identityType: provider.identityType,
      experience: provider.experience,
      professionalBackground: provider.professionalBackground,
      fieldsOfExpertise: provider.fieldsOfExpertise,
      companyName: provider.companyName,
      verificationDocumentBase64: provider.verificationDocumentBase64,
      verificationStatus: provider.verificationStatus,
      rating: provider.rating,
      avatarAsset: avatarAsset,
    );

    await _providerService.updateProvider(updated);
    return updated;
  }
}

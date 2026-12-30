import '../../../services/auth_service.dart';
import '../../../services/provider_service.dart';
import '../models/provider_model.dart';

class ProviderSettingsController {
  final AuthService _authService = AuthService();
  final ProviderService _providerService = ProviderService();

  Future<ProviderModel?> loadProvider() async {
    final uid = _authService.currentUser?.uid;
    if (uid == null) return null;
    return _providerService.getProvider(uid);
  }
}

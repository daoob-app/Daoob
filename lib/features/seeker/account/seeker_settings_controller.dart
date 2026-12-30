import 'package:firebase_auth/firebase_auth.dart';

import '../../../services/seeker_service.dart';
import '../models/seeker_model.dart';

class SeekerSettingsController {
  final SeekerService _seekerService = SeekerService();

  Future<SeekerModel?> loadSeeker() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return null;
    }

    return await _seekerService.getSeeker(user.uid);
  }
}

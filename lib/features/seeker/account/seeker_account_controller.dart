import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../services/seeker_service.dart';
import '../models/seeker_model.dart';

class SeekerAccountController {
  final SeekerService _seekerService = SeekerService();

  Future<SeekerModel?> loadSeeker() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return null;
    }

    return await _seekerService.getSeeker(user.uid);
  }
    /// Opportunities this Seeker finished: applications whose submitted
  /// work the Provider approved (`workApproved` is set when the work is
  /// approved). Same idea as the Provider's completed count. 0 on error.
  Future<int> loadCompletedOpportunitiesCount() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 0;
    try {
      final result = await FirebaseFirestore.instance
          .collection('applications')
          .where('seekerId', isEqualTo: uid)
          .where('workApproved', isEqualTo: true)
          .count()
          .get();
      return result.count ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> updateAvatar(SeekerModel seeker, String avatarAsset) async {
    final updatedSeeker = SeekerModel(
      uid: seeker.uid,
      firstName: seeker.firstName,
      lastName: seeker.lastName,
      email: seeker.email,
      phone: seeker.phone,
      dateOfBirth: seeker.dateOfBirth,
      skills: seeker.skills,
      availableDays: seeker.availableDays,
      timePeriod: seeker.timePeriod,
      weeklyHours: seeker.weeklyHours,
      portfolio: seeker.portfolio,
      rating: seeker.rating,
      avatarAsset: avatarAsset,
    );

    await _seekerService.updateSeeker(updatedSeeker);
  }
}

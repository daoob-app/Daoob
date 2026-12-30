import 'package:firebase_auth/firebase_auth.dart';

import '../../../services/opportunity_service.dart';
import '../../../services/seeker_service.dart';
import '../../../services/skill_service.dart';
import '../../provider/models/provider_opportunity_model.dart';

/// One row of the Seeker's list: the opportunity, plus whether it
/// matches at least one of the Seeker's skills.
class SeekerOpportunityItem {
  const SeekerOpportunityItem({
    required this.opportunity,
    required this.matchesSkills,
    this.providerName,
    this.providerRating,
  });

  final ProviderOpportunityModel opportunity;
  final bool matchesSkills;

  /// Null when the Provider's public profile couldn't be read.
  final String? providerName;
  final double? providerRating;
}

/// The part of a Provider's public profile shown on the card.
class _ProviderSummary {
  const _ProviderSummary({this.name, this.rating});

  final String? name;
  final double? rating;
}

class SeekerOpportunitiesController {
  final OpportunityService _opportunityService = OpportunityService();
  final SeekerService _seekerService = SeekerService();

  /// Published opportunities, with the ones matching the Seeker's skills
  /// first (newest first inside each group).
  ///
  /// Skills are compared by id: both sides (the Seeker's `skills` and the
  /// opportunity's `requiredSkills`) store ids from the Firestore `skills`
  /// collection. Older documents that stored the Arabic name are turned
  /// into ids first, so they still match.
  ///
  /// If the Seeker's profile can't be read, the list is still shown,
  /// just without any "matches" badges.
  Future<List<SeekerOpportunityItem>> loadOpportunities() async {
    final opportunities = await _opportunityService.getPublishedOpportunities();

    final catalog = await _loadCatalog();
    final mySkills = (await _loadMySkills()).map(catalog.idOf).toSet();

        final providers = await _loadProviders(
      opportunities.map((o) => o.providerId).toSet(),
    );

    final items = opportunities.map((o) {
      final matches = o.requiredSkills.any(
        (skill) => mySkills.contains(catalog.idOf(skill)),
      );
      final provider = providers[o.providerId];
      return SeekerOpportunityItem(
        opportunity: o,
        matchesSkills: matches,
        providerName: provider?.name,
        providerRating: provider?.rating,
      );
    }).toList();

    // List.sort isn't guaranteed stable, so keep the newest-first order
    // explicit instead of relying on it.
    items.sort((a, b) {
      if (a.matchesSkills != b.matchesSkills) {
        return a.matchesSkills ? -1 : 1;
      }
      return b.opportunity.postingDate.compareTo(a.opportunity.postingDate);
    });

    return items;
  }

  Future<Map<String, _ProviderSummary>> _loadProviders(
    Set<String> providerIds,
  ) async {
    final entries = await Future.wait(
      providerIds
          .where((id) => id.isNotEmpty)
          .map<Future<MapEntry<String, _ProviderSummary>>>((id) async {
        try {
          final profile =
              await _opportunityService.getProviderPublicProfile(id);
          if (profile == null) return MapEntry(id, const _ProviderSummary());

          final isCompany = profile['identityType'] == 'company';
          final companyName = (profile['companyName'] as String?)?.trim();
          final name = (profile['name'] as String?)?.trim();

          return MapEntry(
            id,
            _ProviderSummary(
              name: isCompany && (companyName?.isNotEmpty ?? false)
                  ? companyName
                  : (name?.isNotEmpty ?? false)
                      ? name
                      : null,
              rating: (profile['rating'] as num?)?.toDouble(),
            ),
          );
        } catch (_) {
          return MapEntry(id, const _ProviderSummary());
        }
      }),
    );

    return Map.fromEntries(entries);
  }

  Future<SkillCatalog> _loadCatalog() async {
    try {
      return await SkillService().getCatalog();
    } catch (_) {
      return SkillCatalog.empty;
    }
  }

  Future<Set<String>> _loadMySkills() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return {};

      final seeker = await _seekerService.getSeeker(user.uid);
      if (seeker == null) return {};

      return seeker.skills.map((s) => s.trim()).toSet();
    } catch (_) {
      return {};
    }
  }
}
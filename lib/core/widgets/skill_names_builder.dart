import 'package:flutter/material.dart';

import '../../services/skill_service.dart';

/// Turns stored skill ids into their Arabic names (read from the
/// Firestore `skills` collection) and hands them to [builder].
///
/// The catalog is read once per app run, so after the first screen the
/// names are there on the first frame. Until then, and if the read
/// fails, [builder] gets an empty list rather than raw ids.
class SkillNamesBuilder extends StatelessWidget {
  const SkillNamesBuilder({
    super.key,
    required this.skills,
    required this.builder,
  });

  final List<String> skills;
  final Widget Function(BuildContext context, List<String> names) builder;

  @override
  Widget build(BuildContext context) {
    final cached = SkillService.cachedCatalog;
    if (cached != null) return builder(context, cached.namesFor(skills));

    return FutureBuilder<SkillCatalog>(
      future: SkillService().getCatalog(),
      builder: (context, snapshot) {
        final catalog = snapshot.data;
        return builder(
          context,
          catalog == null ? const <String>[] : catalog.namesFor(skills),
        );
      },
    );
  }
}

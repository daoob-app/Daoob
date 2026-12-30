import 'package:flutter/material.dart';

import '../../../services/applicant_review_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/count_text.dart';
import '../../../core/widgets/segmented_tabs.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/tip_box.dart';
import '../models/opportunity_applicant_model.dart';
import '../models/provider_opportunity_model.dart';
import 'applicant_assets.dart';
import 'applicant_labels.dart';
import 'applicant_match_ring.dart';
import 'provider_applicant_profile_view.dart';
import 'provider_applicants_controller.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';
import '../../ratings/reputation_badge.dart';

/// Provider -- every applicant on one opportunity, sorted by how well
/// they match it.
class ProviderApplicantsView extends StatefulWidget {
  const ProviderApplicantsView({
    super.key,
    required this.opportunity,
    this.rejectedOnly = false,
  });

  final ProviderOpportunityModel opportunity;

  /// True for the «المرفوضون» page: only rejected applicants, no filters.
  final bool rejectedOnly;

  @override
  State<ProviderApplicantsView> createState() => _ProviderApplicantsViewState();
}

class _ProviderApplicantsViewState extends State<ProviderApplicantsView> {
  late final ProviderApplicantsController _controller =
      ProviderApplicantsController(opportunity: widget.opportunity)
        ..filter = widget.rejectedOnly ? ApplicantsFilter.rejected : null;

  bool _isLoading = true;

  /// Only set when there is no list to show at all (first load failed).
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final error = await _controller.load();
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _loadError = _controller.hasLoaded ? null : error;
    });

    // A refresh failed but the previous list is still on screen.
    if (error != null && _controller.hasLoaded) {
      // The app's own message (no built-in SnackBar).
      AppMessageDialog.error(
        context,
        title: 'تعذر تحديث البيانات',
        message: error,
      );
    }
  }

  Future<void> _retry() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    await _load();
  }

  Future<void> _openApplicant(OpportunityApplicantModel applicant) async {
    // Guards against a double tap pushing the same screen twice.
    if (ModalRoute.of(context)?.isCurrent != true) return;

    // Whether someone was already accepted before opening the profile.
    final wasFilled = _controller.isFilled;

    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProviderApplicantProfileView(
          opportunity: widget.opportunity,
          applicationId: applicant.applicationId,
        ),
      ),
    );

    // The profile screen may have accepted or rejected the applicant,
    // so the list is always read again on return — cheaper than
    // guessing, and correct whichever way the user came back.
    if (!mounted) return;
    await _load();

    // Accepting someone closes the opportunity to applications, so leave
    // this list and go back to the opportunities list.
    if (mounted && !wasFilled && _controller.isFilled) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: HoneycombAppBar(
        title: widget.rejectedOnly ? 'المرفوضون' : 'المتقدمون',
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_hands_on_hips.png',
        title: ApplicantMessages.loadApplicantsFailed,
        message: _loadError!,
        onRetry: _retry,
      );
    }

    final applicants = _controller.visibleApplicants;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
          _buildHeader(applicants.length),
        // Firestore served this from its offline cache, so a status may
        // already have changed on the server.
        if (_controller.isFromCache)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: TipBox(
              ApplicantMessages.staleDataRefresh,
              icon: Icons.cloud_off_outlined,
            ),
          ),
        if (!widget.rejectedOnly && _controller.hasRejected) _buildFilters(),

        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _buildList(applicants),
          ),
        ),
      ],
    );
  }

  /// A white card like the account and settings pages: the honey bar and
  /// the opportunity's title, with the count of the list below inside it.
  /// The app bar says whether this is the applicants or the rejected list.
  Widget _buildHeader(int count) {
    final label = widget.rejectedOnly
        ? 'عدد المرفوضين'
        : (_controller.filter == null ? 'عدد المتقدمين' : 'عدد النتائج');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 24,
                    decoration: BoxDecoration(
                      color: AppColors.honey,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.opportunity.title,
                      style: AppTextStyles.subheadingBold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.groups_outlined,
                    color: AppColors.primaryBlue,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$label: ${CountText.digits(count)}',
                    style: AppTextStyles.captionSemiBold,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Shown only once at least one applicant has been rejected. The same
  /// white bar with a blue selected tab as the opportunities list.
  Widget _buildFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: SegmentedTabs<ApplicantsFilter?>(
        tabs: [
          const SegmentedTab(value: null, label: 'الكل'),
          for (final value in const [
            ApplicantsFilter.pending,
            ApplicantsFilter.rejected,
          ])
            SegmentedTab(
              value: value,
              label: ProviderApplicantsController.filterLabel(value),
            ),
        ],
        selected: _controller.filter,
        onChanged: (value) => setState(() => _controller.filter = value),
      ),
    );
  }

  Widget _buildList(List<OpportunityApplicantModel> applicants) {
    if (!_controller.hasAnyApplicants) {
      return const StateMessageView(
        imageAsset: ApplicantAssets.waiting,
        title: ApplicantMessages.noApplicantsYet,
        message: ApplicantMessages.noApplicantsYetHint,
      );
    }

    final selectedFilter = _controller.filter;
    if (applicants.isEmpty && selectedFilter != null) {
      return StateMessageView(
        imageAsset: ApplicantAssets.waiting,
        title: ApplicantMessages.noApplicantsInTab,
        message: ApplicantMessages.noApplicantsInTabHint(
          ProviderApplicantsController.filterLabel(selectedFilter),
        ),
      );
    }

    final topId = _controller.topMatchApplicationId;

    // No "sorted by" row above the cards: the list is always ordered by
    // match.
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      itemCount: applicants.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final applicant = applicants[index];

        return _ApplicantCard(
          applicant: applicant,
          isTopMatch: applicant.applicationId == topId && applicant.isPending,
          onTap: () => _openApplicant(applicant),
        );
      },
    );
  }

}

class _ApplicantCard extends StatelessWidget {
  const _ApplicantCard({
    required this.applicant,
    required this.isTopMatch,
    required this.onTap,
  });

  final OpportunityApplicantModel applicant;
  final bool isTopMatch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isTopMatch ? AppColors.honey : AppColors.white,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ApplicantMatchRing(
                    score: applicant.matchScore,
                    initial: applicant.initial,
                    avatarAsset: applicant.avatarAsset,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          applicant.fullName,
                          style: AppTextStyles.labelBold,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            ReputationBadge(
                              userId: applicant.seekerId,
                              iconSize: 16,
                              style: AppTextStyles.caption.copyWith(height: 1),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                'قُدّم ${_formatDate(applicant.appliedAt)}',
                                style: AppTextStyles.caption,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isTopMatch)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.honey,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'الأعلى تطابقًا',
                        style: AppTextStyles.captionBold.copyWith(
                          color: AppColors.textBrown,
                        ),
                      ),
                    )
                  else
                    StatusPill.application(
                      status: applicant.status,
                      label: ApplicantLabels.status(applicant.status),
                    ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: AppColors.grey,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ApplicantMatchBar(score: applicant.matchScore),
              if (applicant.matchedSkills.isNotEmpty ||
                  applicant.missingSkills.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final skill in applicant.matchedSkills)
                      _skillChip(skill, matched: true),
                    for (final skill in applicant.missingSkills)
                      _skillChip(skill, matched: false),
                  ],
                ),
              ],
              if (applicant.isRejected) ...[
                const SizedBox(height: 12),
                Text(
                  '${applicant.isRejectedBecauseFilled ? 'سبب الاعتذار' : 'سبب الرفض'}: '
                  '${ApplicantLabels.rejectionReason(applicant.rejectionReason)}',
                  style: AppTextStyles.caption,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _skillChip(String label, {required bool matched}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: matched
            ? AppColors.successLight
            : AppColors.honey.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (matched) ...[
            const Icon(
              Icons.check_rounded,
              size: 14,
              color: AppColors.successDark,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTextStyles.captionBold.copyWith(
              color: matched ? AppColors.successDark : AppColors.textBrown,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${CountText.digits(date.day)}/'
        '${CountText.digits(date.month)}';
  }
}
